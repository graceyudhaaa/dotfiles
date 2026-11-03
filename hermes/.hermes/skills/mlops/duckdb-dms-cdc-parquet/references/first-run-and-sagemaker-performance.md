# First-run and SageMaker performance

Verified Frodo incident pattern:

- A missing Feature Group can be handled by the existing loader's create-if-missing path, but eager metadata lookup may fail before the loader is reached.
- Once startup is made safe, a first-run full Redshift extract can produce hundreds of thousands of rows. Combining that Pandas dataframe with embedding generation on `ml.t3.medium` (4 GiB) caused a SageMaker Processing Job memory failure.
- A DMS day glob is not a cheap row filter: DuckDB opens/scans every matching Parquet object, then applies the timestamp predicate. A 30-day bootstrap scan can take many minutes and fail during S3 HTTP transfer.
- Safer bootstrap behavior is full Redshift load using Redshift descriptions, then DMS enrichment only on later incremental runs. If bootstrap DMS is required, enumerate exact object keys and process batches.
- Diagnose apparent hangs from the Processing Job, not only the pipeline status: inspect `FailureReason`, resolved `AppSpecification.ImageUri`, instance type, timestamps, and the CloudWatch log tail. A pipeline may remain `Executing` briefly after its Processing Job has already failed.

Useful AWS checks:

```bash
aws sagemaker describe-processing-job --processing-job-name <job> --region ap-southeast-1
aws sagemaker list-pipeline-execution-steps --pipeline-execution-arn <arn> --region ap-southeast-1
aws logs get-log-events --log-group-name /aws/sagemaker/ProcessingJobs --log-stream-name <stream> --region ap-southeast-1 --start-from-head
```
