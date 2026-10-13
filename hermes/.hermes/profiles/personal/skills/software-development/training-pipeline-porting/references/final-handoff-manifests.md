# Final Handoff Manifests and SageMaker Tarballs

Use this reference when a retraining pipeline must hand off a fixed set of model artifacts.

## Contract

Treat SageMaker's `model.tar.gz` as internal training transport. It is not a standalone final-output contract. Publish `training_manifest.json` explicitly through the repository's S3 utility at the export/publishing boundary, for example:

```python
s3_utils.write_json_to_s3(manifest, manifest_uri)
```

Keep a local directory containing exactly the declared final filenames for offline verification. Inject the uploader in tests and assert both the call and payload without contacting AWS. The manifest must use stable filenames or S3 URIs, never container-local paths.

## Preservation rule

Before changing a retraining task, inspect its existing extraction, embedding, exporter, and archive behavior. Do not replace production queries or model semantics with placeholder queries or metadata-only transformers merely to make the pipeline graph build. Add cloud-I/O seams around the existing behavior; if a transformer or evaluator remains incomplete, report it as a blocker rather than calling the migration complete.

## Verification

- Assert the local handoff directory contains exactly the five declared files.
- Assert `S3Utils.write_json_to_s3` receives the manifest and explicit URI.
- Assert the ProcessingStep passes the manifest URI at runtime.
- Verify the manifest contains no `/opt/ml/...` or other local-only paths.
- Keep AWS upsert/start and remote execution outside offline tests.
