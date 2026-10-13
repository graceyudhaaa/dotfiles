# CI, Image, and Runtime-State Boundaries

Use this when a SageMaker Processing job runs code from both a pipeline repository and a container image.

## Verified investigation sequence

1. Read the complete traceback and identify whether the failing path is the uploaded `ProcessingStep.code` script or an image-baked import.
2. Inspect CI job rules and the exact pipeline ref/SHA. A green feature-branch pipeline may contain only SAST/manual jobs and no image build.
3. Inspect the pipeline definition's resolved image URI; do not infer it from the image job name. `settings.toml` may define `frodo-stg` while a pipeline module hardcodes `frodo`.
4. Query the actual Processing Job with `aws sagemaker describe-processing-job` and verify `AppSpecification.ImageUri`, role ARN, and status.
5. Retrieve the pipeline step metadata for the Processing Job ARN, then read `/aws/sagemaker/ProcessingJobs/<stream>` CloudWatch events. The starter job succeeding proves only submission, not application success.
6. Test IAM separately with `head-object` and `list-objects-v2` using the same role/session when possible. Do not conflate S3 permission failures with DuckDB HTTP transfer failures.

## Failure patterns

- `/opt/ml/processing/input/code/*.py` is commonly uploaded per execution, while `/opt/ml/code/<package>` is commonly baked into the image. They can come from different commits.
- An image build can finish before an execution starter yet still be irrelevant if the pipeline references another tag.
- A missing Feature Group can be handled by the load step while an earlier `describe_feature_group` call still aborts startup. Trace first-run state through every stage.
- A first full Redshift load followed by a DMS read over dozens of daily globs may be operationally unsafe: SQL timestamp predicates do not necessarily prune S3 object discovery. Use an explicit first-run policy, such as Redshift fallback plus Feature Group creation, and enable bounded DMS enrichment on watermark-based incremental runs unless a validated backfill exists.

## Evidence standard

Report separately: CI build status/timing, resolved Processing Job image URI, application logs, and final SageMaker execution status. A successful CI starter job or pipeline submission is not evidence that the Processing container used the intended image or completed successfully.
