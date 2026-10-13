# Local STG retraining reproduction

This reference records a concrete implementation pattern for reproducing a retraining graph locally.

## Stage order

```text
get_user_data -> generate_ads_embedding -> refit_transformers -> retrain_model -> export_onnx_models
```

Do not call the SageMaker graph builder for this purpose. Call task-level functions or extracted pure helpers.

## Local artifact contract

```text
experiments/data/stg/local-pipeline/
├── users_data/
├── ads_data/recent/all_ads_text.parquet
├── artifact/recent/manifest.json
├── embeddings/{keys.npy,embeddings.npy,embedding_manifest.json}
├── refit/
├── model/
└── final/
```

The manifest should point to local files for the local run. The embedding arrays must be generated from the locally materialized ad data, not copied from the published S3 artifact.

## Reusable seams

- User-data extraction can often accept an injected query reader and a null uploader, allowing live read-only extraction with local output.
- Embedding generation should be a callable that accepts local ad data, an embedding client, and an output directory. Avoid modules that create a Bedrock client, read S3, or upload at import time.
- Refitting should accept both `s3://` URIs and local paths, but local paths must remain local and must not be routed through an uploader.

## Validation lessons

- Embedding lookup failures expose coverage gaps: compare every ad ID in every training/validation chunk with `str()`-normalized embedding keys before fitting and again before training.
- A previous-price scaler can receive zero rows when conversion errors are broadly swallowed. Diagnose the first conversion failure, use the correctly cased `Unknown` bucket explicitly, and only use a neutral baseline when history is genuinely absent.
- A fitting stage may require existing base transformer architecture JSON even when learned statistics are refitted. Treat bootstrapping those base files as a separate, explicit prerequisite; do not silently substitute published S3 defaults.
- Keep live flags false by default and bound epochs/batches for local smoke runs.

## Reporting

Report separately: what was implemented, what was executed locally, what remained disabled (STG/Bedrock), and any unrelated broader-suite failures. Never report a full STG validation when only local syntax or focused tests ran.
