# Retraining fast-validation mode, manifest field ownership, and small-window splits

Session-specific contract learned while iterating a Gandalf-style retraining
pipeline end to end (stg/prd). Covers: reusing archive artifacts while keeping
refit before training, how to read a retraining failure by manifest-field
ownership, and the chunk-split truncation bug class that produces "training
data produced no batches".

## 1. Existing-artifacts fast-validation mode (use_existing_artifacts)

Use case: the user wants to validate the training step without re-running the
long upstream steps (Redshift user-data retrieval, embedding generation). They
already have a prior run's archive artifacts.

Correct graph when `use_existing_artifacts = true`:

```
existing archive prefix (manifest + keys + embeddings)
        |
        v
RefitTransformersStep  --writes--> recent prefix (refitted transformers + manifest with transformer URIs)
        |
        v
RetrainModelStep  (ads_embedding channel = existing archive prefix;
                   artifacts channel = refit step's recent output;
                   depends_on = [refit step])
        |
        v
ExportOnnxModelsStep (transformers input = refit step's recent output)
```

Do NOT remove the refit step in existing-artifacts mode. The refit step is
what populates `manifest.user_transformer` / `manifest.ad_transformer`;
training depends on it because it consumes the refit-produced manifest.

Key wiring details:
- Refit reads the EXISTING archive manifest (`--manifest-uri` = `<existing
  artifacts prefix>/manifest.json`, mounted at the artifact input dir); base
  transformers still come from the defaults (`default_user_transformer.json`,
  `default_ad_transformer.json`).
- Extract manifest-population into an explicit, tested method (e.g.
  `populate_transformer_uris(manifest, s3_output_uri, prefix)`) called from
  `write_artifacts` for both recent and archive outputs. It fills only the
  transformer fields; it must preserve every other field (chunks, keys,
  embeddings, counts).
- Training's artifacts channel must point at the REFIT step's recent output
  (a SageMaker `Properties` reference), not the static archive prefix, so the
  training job sees the populated manifest plus the refitted transformer JSONs.
- `depends_on` is required: static S3 URIs do not create graph edges; the
  refit -> retrain edge must be explicit.

### Image vs pipeline-source bundling — the classic "fix didn't take" trap

The training entrypoint (`train.py` + application package) is NOT baked into
the image in the way you might assume: the pipeline definition module packs
the source directory at pipeline-BUILD time (`shutil.copytree(root, source_dir)`)
and SageMaker uploads it with the training job. Consequences:
- Re-running the same pipeline execution after a code change still runs the
  OLD code.
- A traceback whose message matches the pre-fix source (line numbers, error
  text) means the job ran a stale bundle. Verify by comparing the traceback
  message against the current working tree before assuming the fix failed.
- Deployment sequence for any entrypoint fix:
  1. commit the change,
  2. rebuild/push the image if the change is in image-baked code,
  3. `python -m pipelines.<feature>.pipeline upsert` (ENV=...) — this is what
     bundles the training source into the job,
  4. start a NEW execution.
- Traceback timestamps can be identical to an earlier report when the user
  re-pastes the same failed run — treat identical timestamps as a red flag for
  "stale run", not evidence the fix failed.

## 2. Manifest-field ownership — reading a retraining failure

A retraining manifest is written by several steps; each owns specific fields:

| Field | Owned by | Notes |
|---|---|---|
| `chunks`, `num_of_rows`, `all_ads_count`, `all_ads_text` | user-data step | chunk URIs point at the ARCHIVE prefix |
| `keys`, `embeddings` | embedding step | recent + archive copies |
| `user_transformer`, `ad_transformer` | REFIT step | initialized to `null` by earlier steps BY DESIGN |

Debugging rule: a `null` transformer field in the manifest is NOT a data bug —
it means the refit step did not run or its output was not consumed. Trace which
step owns the field before "fixing" the manifest.

Resolver strategy for training: prefer the manifest field when it is a valid
`s3://` URI (download it), else fall back to the transformer JSONs mounted in
the artifacts channel. When mounting an archive prefix directly, the
transformers live at the channel ROOT next to `manifest.json`; when mounting
refit recent output, they may live under `transformers/`. Check both locations
and return the ACTUAL resolved path (not a fixed subdirectory). Raise only when
neither source exists, naming the exact paths checked.

## 3. Small-window chunk splits — the int() truncation bug class

Symptom: training job fails with `RuntimeError: The training data produced no
batches` (or `StopIteration` inside DataLoader) right after a "Chunk split"
log line.

Classic cause:

```python
train_chunks = chunk_uris[: int(len(chunk_uris) * 0.8)]  # int(1*0.8) == 0!
```

`int()` truncates, so a single chunk (stg with data_days=1) silently yields an
empty train split. Never compute split boundaries with `int(percent*len)`
without a floor of 1. Extract a tested helper, e.g.
`split_chunk_uris(chunks) -> (train, val, test)`:

- raise `ValueError` on an empty chunks list (fail loudly, never train on
  nothing);
- guarantee at least one training chunk whenever any chunk exists;
- val/test = `ceil(10%)` each (or `max(1, ...)`), train = the remainder;
- keep the partition exhaustive and order-stable (`train + val + test ==
  chunks`).

Contract table to test: total=1 -> 1/0/0, 3 -> 1/1/1, 10 -> 8/1/1, 90 -> 72/9/9.

### Validation must be skippable for small windows

The Trainer raises `ValueError: Validation loader produced no batches` when
val is empty — with the 1-chunk stg window that crash happens at the end of
every epoch, AFTER training already worked. Fix: when the validation loader
yields zero batches, log `[val] ... no validation chunks available; skipping
validation` and return from the epoch (do not divide by zero, do not raise).
Keep the train-batches==0 guard raising loudly. prd (90 chunks -> 72/9/9)
keeps real validation. Note the test split is not iterated by the current
trainer flow, so an empty test split is harmless.

When unit-testing the Trainer, mocks must return real torch tensors (tower
outputs, classifier `compute_loss` results) and `device` must be a real
`torch.device("cpu")` — `MagicMock()` breaks `autocast(device_type=...)`
("Expected `device_type` of type `str`, got MagicMock").

## 4. Offline verification of the built graph (no AWS)

`pipeline.definition()` and `step.arguments` trigger REAL uploads (code bundle
to the default bucket) — do not call them offline. Inspect constructed step
objects instead:

- `pipeline.steps` -> names in order; assert the exact ordered list for each
  mode (existing mode = [refit, retrain, export]).
- `step.depends_on` -> list of step OBJECTS; assert `[d.name for d in ...]`.
- `step.job_arguments` -> raw CLI args (no upload side effect).
- `step.inputs` -> `channel.config["DataSource"]["S3DataSource"]["S3Uri"]`.
  Static URI = plain str; refit-output reference = SageMaker `Properties`
  whose `.expr` is `{'Get': "Steps.<StepName>.ProcessingOutputConfig.Outputs['<output_name>'].S3Output.S3Uri"}`.
  Assert on the expr string; mind single vs double quotes in the assertion.
- Processing `step.inputs` entries carry `.source`; SageMaker property
  references are objects with `.step_name` / `.path` — assert on those
  attributes rather than string endings.

Build the pipeline with faked env (`ENV=stg`, fake region/credentials) and
patched secret helpers (`get_secret_sagemaker`, `get_secret_config`) that
return placeholder ARNs/values. If the built graph shows the NON-existing
mode, check the settings flag first — a `use_existing_artifacts = false` in
config makes the whole verification probe the wrong branch.
