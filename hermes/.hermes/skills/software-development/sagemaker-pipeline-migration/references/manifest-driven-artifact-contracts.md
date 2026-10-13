# Manifest-driven artifact contracts for unified retraining pipelines

Failure chain observed in a unified retraining pipeline (Gandalf, SageMaker
Processing + Training), in order, with the durable fix for each. The same
patterns apply to any multi-step retraining pipeline that passes a manifest
between steps.

## Contract 1: recent + archive outputs for every artifact, recent feeds the next step

Every artifact family (users_data, ads_data, artifacts/manifest, transformers,
embeddings, models) gets two `ProcessingOutput`s: a stable `recent/` prefix and
a monthly `archive/YYYY/MM/` prefix (business timezone, computed at runtime in
the task, never in pipeline construction). The `recent` output is the one wired
into downstream `ProcessingInput`/`TrainingInput` sources via step properties;
the archive is retention/audit only.

```python
ProcessingOutput(
    output_name="artifact_recent_output",
    source="/opt/ml/processing/output/artifact/recent",
    destination=f"{s3_output_uri}/retraining/artifacts/recent/",
),
ProcessingOutput(
    output_name="artifact_archive_output",
    source=settings.get("retraining.artifacts_archive_output_dir"),
    destination=f"{s3_output_uri}/retraining/artifacts/archive/",
),
```

Pitfall: the singular/plural prefix is a contract, not a typo. Verify the
actual S3 keys before "fixing" any path. A pipeline that mixes
`retraining/artifact/` (wrong) and `retraining/artifacts/` (real keys) fails
with `HeadObject 404` in the consumer. Sweep with
`grep -rn "retraining/artifact/"` after any rework.

## Contract 2: manifest provenance — mount, don't re-download shared prefixes

Symptom: refit step downloaded `--manifest-uri
s3://.../retraining/artifacts/recent/manifest.json` from S3 while the
embedding step wrote its own manifest to the same prefix. The refit step could
read a stale/overwritten manifest or fail when the key did not exist yet.

Fix: the producing step's recent output is the only legitimate manifest source.

```python
# pipeline.py — RefitTransformersStep
"--manifest-uri",  f"{s3_output_uri.rstrip('/')}/retraining/artifacts/recent/manifest.json",
"--manifest-input-path", "/opt/ml/processing/input/artifact/manifest.json",
...
ProcessingInput(
    source=get_users_data_step.properties.ProcessingOutputConfig.Outputs[
        "artifact_recent_output"
    ].S3Output.S3Uri,
    destination="/opt/ml/processing/input/artifact",
),
```

```python
# refit_transformers.py — mounted file wins, S3 URI is only the fallback
if manifest_input_path is not None and manifest_input_path.is_file():
    manifest_path.write_text(manifest_input_path.read_text(encoding="utf-8"), encoding="utf-8")
else:
    download_s3_file(manifest_uri, manifest_path)
```

Rules:
- A static S3 URI in `job_arguments` creates NO graph edge; a step-property
  `ProcessingInput.source` creates the `depends_on` ordering automatically.
  Still add `depends_on=[producer_step]` explicitly.
- Regression test: monkeypatch `download_s3_file`, provide the mounted
  manifest, run the refit function with a real chunk parquet and real base
  transformer JSONs, and assert the manifest URI is NOT in the download list
  while the chunk + base transformer URIs are.

## Contract 3: training consumes transformers via manifest URIs, not local filenames

Symptom: training job mounted the refit step's recent output (which contains
`user_transformer.json`, `ad_transformer.json`, `manifest.json`) but
`train.py` loaded `ARTIFACTS_PATH / "default_user_transformer.json"` ->
`FileNotFoundError`. The `default_*` files exist only in the shared
base-artifacts prefix and are never mounted in the training container.

Fix (manifest method): the refit step writes the exact S3 URIs into the
manifest fields it owns:

```python
manifest["user_transformer"] = f"{prefix}/user_transformer.json"
manifest["ad_transformer"] = f"{prefix}/ad_transformer.json"
```

recent prefix: `s3://{bucket}/retraining/artifacts/recent/...`
archive prefix: `s3://{bucket}/retraining/artifacts/archive/YYYY/MM/...`

Training entrypoint then:

```python
download_s3_file(manifest["user_transformer"], transformers_dir / "user_transformer.json")
download_s3_file(manifest["ad_transformer"], transformers_dir / "ad_transformer.json")
UserTransformer(user_transformer=user_transformer_path, ads_transformer=ad_transformer_path, ...)
AdTransformer(base_ad_transformer=str(ad_transformer_path), ...)
```

The training `artifacts` channel is the refit step's `artifact_recent_output`,
so the manifest that arrives there is the one with the populated transformer
URIs. Do not also mount the raw get_users_data manifest into training.

## Contract 4: manifest data references point at immutable archive objects

The ticket contract: "the chunks uri stored in manifest will be using the
archival s3 uri". Both the recent manifest and the archive manifest reference
the archive chunk URIs and the archive all-ads-text URI, never the overwritten
`recent/` objects. Recent prefixes are write-once-every-run; archive objects
are immutable snapshots.

## Contract 5: source-text regression tests for import-heavy modules

`train.py` / `generate_ads_embedding.py` build torch models and cloud clients
at import time. Do not import them under pytest. Assert the runtime contract on
the source text:

```python
train_source = Path("gandalf/train.py").read_text()
assert 'manifest["user_transformer"]' in train_source
assert "default_user_transformer.json" not in train_source
assert 'download_s3_file(manifest["user_transformer"]' in train_source
```

Test pure helpers (`write_artifacts`, `_write_manifest`, `archival_output_dir`)
directly with monkeypatched downloads and fixed dates; use a real chunk
DataFrame written to parquet with the exact feature columns the refit reads.

## Compliance-review checklist for this class of pipeline

- [ ] Every artifact family has recent + archive outputs; recent is wired to
      the next step via step properties.
- [ ] Singular/plural prefix matches the actual S3 keys everywhere (sweep).
- [ ] Each step's manifest input is a mounted ProcessingInput from the
      producer's recent output, not a re-downloaded shared prefix.
- [ ] Refit publishes transformer URIs into manifest fields; training consumes
      them; no `default_*` filenames in the training entrypoint.
- [ ] Manifest chunks/all-ads-text reference archive URIs.
- [ ] Archive partition `YYYY/MM` computed at runtime in the business timezone.
- [ ] Full ordered step list restored in `Pipeline(steps=[...])`; no step left
      commented out "for testing".
- [ ] Pipeline passes `--s3-output-uri` (or equivalent root) so tasks can
      build absolute artifact URIs without string-slicing manifest keys.
