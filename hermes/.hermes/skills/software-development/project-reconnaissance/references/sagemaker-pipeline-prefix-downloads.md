# SageMaker pipeline input-prefix investigation

Use this when a SageMaker Processing step reports an S3 download failure, especially an illegal key sequence such as `//`.

## Validated workflow

1. Confirm credentials independently with a read-only identity call (`aws sts get-caller-identity`).
2. List recent pipeline executions, then call `list-pipeline-execution-steps` for the exact execution ARN. The step-level `FailureReason` is more actionable than the top-level pipeline failure.
3. Read `describe-pipeline` and inspect the deployed `PipelineDefinition`, especially `ProcessingInputs` and `ProcessingOutputConfig` for the failed step.
4. If a downstream input points at `s3://bucket/` or another broad shared prefix, treat that as the primary suspect: SageMaker can recursively download unrelated objects, so a malformed object from another workload can fail a job that never produced or consumed it.
5. Compare deployed configuration with local source and recent commits. In the motorcycle-pricing case, the deployed postprocessing output was `s3://ml-2w-pricing-model-stg/`; the safe fix was the dedicated prefix `s3://ml-2w-pricing-model-stg/motorcycle-prices-v1/stg/postprocessed-results/`.
6. Add a regression assertion that the output uses a dedicated prefix and that the bucket-root URI is absent. Run the focused tests.

## Important distinction

A double slash in a Feature Store/offline-store object path may be the triggering malformed object, but changing botocore or the downloader alone is not sufficient when a downstream ProcessingInput scans the entire bucket. Fix artifact scope at the producer/consumer boundary first.

## Side-effect warning

Pipeline definition modules may execute `pipeline.upsert()` and `pipeline.start()` at import time, and SDK compilation may upload source files to S3. Do not import such modules as supposedly read-only definition checks unless uploads and state-changing calls are explicitly isolated. Prefer static config parsing, focused contract tests, or a dedicated dry-run builder. Never start or upsert staging/production resources without explicit readiness.