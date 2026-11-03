# Container runtime failures and script-style task testing

Session-specific contracts for the Gandalf-style retraining pipeline runtime:
transient model-API failures, exit-crash teardown, and how to unit-test a
SageMaker task script that executes side effects at import time.

## 1. Transient Bedrock model errors — always retry with backoff

Symptom: `GenerateAdsEmbeddingStep` dies on
`botocore.errorfactory.ModelErrorException` with message
"The system encountered an unexpected error during processing. Try your
request again." The failing text is often an ordinary ad string — the text is
NOT the problem; the request hit a transient service blip or throttle.

Why it kills the job: the step streams tens of thousands of texts with a
`ThreadPoolExecutor(max_workers=10)`, and the invoke wrapper had NO retry. One
transient failure propagates out of `executor.map(...)` and aborts the whole
Processing job.

Fix pattern (bounded, explicit, testable):

```python
def __init__(self, region_name: str, client=None):
    self.client = client or boto3.client("bedrock-runtime", region_name=region_name)
    self.max_attempts = 3  # injectable client param exists for tests

def invoke_titan_embedding_model(self, model_id: str, input_text: str) -> dict:
    last_error = None
    for attempt in range(self.max_attempts):
        try:
            ... invoke_model(...) ... return dict_result
        except Exception as e:
            last_error = e
            if attempt < self.max_attempts - 1:
                time.sleep(0.5 * (2 ** attempt))  # 0.5s, 1s
    raise RuntimeError(f"Failed to invoke Titan Embedding model: {last_error}")
```

- Retry ALL exceptions from the invoke (Bedrock wraps transient AND permission
  issues in `ModelErrorException`; distinguishing them is unreliable).
- After exhaustion, still raise loudly — never return a placeholder embedding.
- The default `max_attempts` of 3 with 0.5s/1s backoff keeps a 10-worker step
  from hammering a downed endpoint; tune if throttling persists.
- Cross-region note: the embedding model may legitimately live in a different
  region than the pipeline (e.g. `us-east-1` Titan v2 while the pipeline runs
  `ap-southeast-1`). Flag it, don't "fix" it, unless the model is unavailable
  there.

Test matrix (mock `boto3.client` at exec; inject a fake client):
1 call on success, exactly 3 calls when 2 transient failures precede success,
RuntimeError + exactly 3 calls on persistent failure. Patch `time.sleep` in
tests so backoff never actually sleeps.

## 2. Exit-code 139 after training SUCCEEDED — pyarrow S3 teardown segfault

Symptom: logs show all epochs completed, `Training finished`, checkpoint and
`training_manifest.json` SAVED — then `Segmentation fault (core dumped)` and
exit 139. The work succeeded; the crash is at interpreter shutdown.

Root cause: `S3RecDataset` streams chunk parquet files through
`pyarrow.dataset` + `pyarrow.fs` from `s3://`. PyArrow initializes its native
S3 subsystem on first use and, unless explicitly finalized, segfaults at
process exit (`FinalizeS3 was not called even though S3 was initialized. This
could lead to a segmentation fault at exit`). This is a library teardown race,
not a training-logic bug.

Fix — explicit shutdown block at the END of the training script, AFTER the
checkpoint/manifest are written:

```python
for loader in (train_loader, val_loader, test_loader):
    try:
        if hasattr(loader, "shutdown"):
            loader.shutdown()          # kill DataLoader workers first
    except Exception:
        pass
try:
    gc.collect()                        # drop pyarrow fs/dataset objects
    pyarrow.fs.finalize_s3()            # official teardown; safe to call once
except Exception:
    pass
```

- Guard every step: cleanup must never fail the run.
- `finalize_s3()` is safe both after S3 init and when S3 was never touched
  (CPU-only path) — verify with a one-liner before deploying.
- Also call `loader.shutdown()` on `LimitedLoader`-wrapped loaders if they
  expose it; harmless if not.
- A source-based regression test is the practical check here (native segfaults
  are not reproducible in a unit test): assert the shutdown block exists after
  the "Saved manifest" print, in order shutdown -> gc.collect -> finalize_s3.
  Anchor substring searches at the loop line (`for loader in (train_loader`)
  — the explanatory COMMENT mentions `finalize_s3()` earlier, which makes
  naive `source.index()` ordering assertions fail.

## 3. Testing script-style SageMaker task modules

Task files like `generate_ads_embedding.py` are scripts: they construct
clients, mkdir `/opt/ml/...`, download from S3, and process data at MODULE
LEVEL. `import module` runs all of it — PermissionError on `/opt/ml`,
NoCredentialsError, and 100k-embedding loops included.

Recipe: load only the class under test via `importlib.util.spec_from_file_location`
+ `exec_module`, with module-level dependencies patched during the exec:

```python
spec = importlib.util.spec_from_file_location("mod_under_test", TASK_PATH)
module = importlib.util.module_from_spec(spec)
with (
    mock.patch("boto3.client", return_value=mocked_client),
    mock.patch("pathlib.Path.mkdir"),
    mock.patch("pathlib.Path.is_file", return_value=True),
    mock.patch("pathlib.Path.read_text", return_value='{"all_ads_count": 1, ...}'),
    mock.patch("pandas.read_parquet", return_value=pd.DataFrame(...)),
    mock.patch("scarlet_mlops.utils.s3.S3Utils.download_file"),
    mock.patch("numpy.save"),
    mock.patch("pathlib.Path.write_text"),
):
    spec.loader.exec_module(module)
return module.AmazonBedrockClient
```

Each additional unmocked side effect surfaces as the NEXT error (mkdir ->
manifest is_file -> S3 download -> np.save): iterate until import completes.
Patching module attributes pre-import does NOT work (`from X import Y` style
names don't exist yet); patch the SOURCE of the side effect instead.

Mock-body pitfalls that cost time:
- Mocked model responses must contain VALID JSON:
  `b'{"embedding": [0.1] * 256}'` fails `json.loads` — build
  `json.dumps({"embedding": [0.1] * 256}).encode()`.
- The module-level code path runs the FULL loop over the mocked DataFrame, so
  the module-level `invoke_model` mock must also return a valid response body.
- Trainer/autocast tests need real `torch.device("cpu")` and tower/classifier
  mocks returning real tensors — MagicMock devices break `autocast`.

## 4. Complete-mode graph (use_existing_artifacts = false)

Full stg/prd chain (all five steps):

```
GetUsersDataStep -> GenerateAdsEmbeddingStep -> RefitTransformersStep
                   -> RetrainModelStep -> ExportOnnxModelsStep
```

dependencies: GetUsersData depends on nothing; GenerateAdsEmbedding and
RefitTransformers depend on GetUsersData; Retrain depends on
[GenerateAdsEmbedding, RefitTransformers]; Export depends on
[RetrainModelStep, RefitTransformers]. Retrain's ads_embedding channel is
GenerateAdsEmbedding's recent output (not the static archive URI); artifacts
channel is Refit's recent output; refit's manifest-uri is the RECENT manifest
`.../retraining/artifacts/recent/manifest.json`. Offline-verify by building
with faked env/secrets and asserting `[d.name for d in step.depends_on]`.
