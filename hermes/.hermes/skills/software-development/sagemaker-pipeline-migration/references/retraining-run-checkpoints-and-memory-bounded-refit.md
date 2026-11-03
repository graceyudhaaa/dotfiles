# Retraining run checkpoints and memory-bounded refit

Use this reference when a scheduled SageMaker retraining graph must retry after a downstream failure without repeating expensive upstream work, or when transformer refitting exhausts Processing memory.

## Run-window checkpoint contract

Stable identity:

```text
<planned_start_iso_without_colons>__<planned_end_iso_without_colons>
```

Example:

```text
20260907T0000+0700__20260908T0000+0700
```

Immutable layout:

```text
s3://<bucket>/retraining/runs/<run_key>/users_data/...
s3://<bucket>/retraining/runs/<run_key>/ads_data/...
s3://<bucket>/retraining/runs/<run_key>/artifacts/...
s3://<bucket>/retraining/runs/<run_key>/embeddings/...
s3://<bucket>/retraining/runs/<run_key>/checkpoints/get_users_data.json
s3://<bucket>/retraining/runs/<run_key>/checkpoints/generate_ads_embedding.json
```

Checkpoint example:

```json
{
  "run_key": "20260907T0000+0700__20260908T0000+0700",
  "step": "generate_ads_embedding",
  "status": "SUCCEEDED",
  "outputs": {
    "manifest": "s3://.../embeddings/manifest.json",
    "keys": "s3://.../embeddings/keys.npy",
    "embeddings": "s3://.../embeddings/embeddings.npy"
  }
}
```

Write the checkpoint only after every output is complete and validated. Read it back after upload. On restore, validate metadata and probe every referenced URI; for embeddings also validate key count, embedding row count, and embedding dimension. Any miss or invalid artifact is a cache miss and must execute the step normally.

Keep the normal graph published:

```text
GetUsersDataStep -> GenerateAdsEmbeddingStep -> RefitTransformersStep
                 -> RetrainModelStep -> ExportOnnxModelsStep
```

Do not use graph-construction flags such as `use_existing_artifacts` as the routine retry mechanism. That changes future scheduled runs. A retry with the same run key restores successful upstream outputs; a new run key starts at extraction. Keep partial extraction recovery (`resume_from_archive`) as a separate mechanism.

## Memory-bounded refit recipe

1. Load the manifest and transformer JSON declarations.
2. Derive the ordered union of required source columns.
3. For each transformer component, iterate the manifest chunk URIs independently.
4. Download one parquet chunk into a temporary file and project only required columns.
5. Fit only that component. Use disk-backed arrays for numeric/scaler input or bounded categorical accumulators; do not retain all chunk DataFrames.
6. Delete projected frames, temporary files, and component state in `finally`; call `gc.collect()` after release.
7. Update fitted attributes and required constructor parameters in the original JSON structure.
8. Reload the JSON through the production transformer loader and transform a bounded validation frame.
9. Write Processing outputs only after validation. Let SageMaker/manual upload publish validated artifacts, then publish any run checkpoint last.

Useful instrumentation events are `component_started`, `component_finished`, `chunk_released`, and `component_released`, with an `active_components` count. Tests should assert component isolation, chunk cleanup, updated JSON values, successful reload/transform, and no publication on validation failure.

## Offline test matrix

- Missing checkpoint: expensive step executes.
- Valid same-window checkpoint: all referenced outputs restore and expensive work is skipped.
- Invalid checkpoint or missing referenced object: normal execution occurs.
- Different run key: no reuse of another window's outputs.
- Checkpoint upload/read-back occurs only after output validation.
- Retry after refit failure: both upstream steps restore; refit executes again.
- New scheduled window: extraction executes from the beginning.
- Pipeline definition: all five graph steps remain present and ordered.
- Refit: selected components fit independently, JSON changes are preserved, reloaded transformer transforms validation data.

Use fake S3 clients and local parquet/JSON fixtures. Do not require AWS credentials or a live SageMaker execution for these tests.
