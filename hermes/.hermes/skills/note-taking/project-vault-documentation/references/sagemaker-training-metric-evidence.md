# SageMaker training metric evidence

Use this workflow when documenting quantitative training evidence in an Obsidian project note or email draft.

## Evidence workflow

1. Read the target note first and append a clearly delimited evidence section; use a targeted patch so existing prose remains byte-for-byte unchanged.
2. Resolve the pipeline name and AWS region from repository configuration or the explicitly requested environment. Query `list-pipeline-executions` and choose the relevant successful execution by environment and date, recording its full execution ARN.
3. Query `list-pipeline-execution-steps` for that execution. Record step names/statuses and the Processing Job ARN/name for the training step. Do not equate a successful pipeline execution with a successful training metric result until the training job and logs are inspected.
4. Query `describe-processing-job` for the training job. Capture status, start/end timestamps, instance type/count, image URI, failure reason, and output S3 URI. Redact credentials, role payloads, and secret values.
5. Read CloudWatch logs from `/aws/sagemaker/ProcessingJobs`. Log streams commonly use `<processing-job-name>/algo-1-<timestamp>`. `get-log-events` can return a paginated result; loop using `nextForwardToken` until the token is stable. Never aggregate metrics from a truncated first page.
6. Parse exact emitted metric lines rather than inventing metrics. For training logs, useful quantitative fields may include chunk split, batches per epoch, batch size, feature dimensions, per-epoch loss, per-epoch validation loss, epoch duration, completion markers, checkpoint name, and manifest name. Preserve the metric's original meaning and sign; do not relabel a custom alignment loss as accuracy, AUC, or generic model quality.
7. Verify output artifacts with `aws s3 ls --recursive` or object metadata. Record artifact count and names only when the exact destination was read back. Distinguish artifact handoff from model serving or production acceptance.
8. Calculate derived totals with a tool, not mental arithmetic, and state the derivation (for example, sum of logged epoch durations). Keep raw values and rounded summaries consistent.
9. Append only verified facts. If validation/test metrics are absent, say so explicitly; if validation was skipped, record that limitation. A completed training job proves execution and artifact production, not recommendation quality or serving readiness.
10. Read the changed note back and verify that the original content remains present and that the new section contains the exact execution identifier, environment, metric scope, and limitations.

## Recommended evidence shape

- Source and scope: environment, pipeline name, execution ARN, status, timestamp window.
- Compute/job: training Processing Job, image, instance type/count, device, duration.
- Data/training volume: chunks or files, train/validation/test split, batch size, batches per epoch, epochs, feature dimensions.
- Metrics: per-epoch training metric and validation metric with units/semantics preserved.
- Outputs: checkpoint, manifest, exact S3 destination, artifact names/count.
- Boundary: what is verified versus what remains unverified (for example, serving promotion or business-quality acceptance).

## Cost evidence for retries and multi-environment runs

When the note needs the real retraining cost rather than only the successful PRD run:

1. Enumerate pipeline executions for both PRD and STG across an explicit Cost Explorer date window. Preserve execution ARN, short execution ID, status, display name, and start time; do not infer retries from display names alone.
2. Query Cost Explorer with the exact `sagemaker:pipeline-execution-arn` tag values, using `UnblendedCost` and an explicit `End` date (Cost Explorer treats `End` as exclusive). Group or reduce results programmatically by execution ARN and reconcile every non-zero cost to a listed execution.
3. Calculate separate totals for PRD succeeded, PRD failed retries, PRD stopped, STG succeeded, STG failed, and combined matched cost. Report zero-cost/unmatched executions as a coverage caveat rather than silently excluding them.
4. For instance-level attribution, group by `USAGE_TYPE` and match values such as `APS1-Processing:ml.c5.2xlarge` to the Processing Job's `InstanceType`. Compare billed hours with the job's actual `CreationTime`/`ProcessingStartTime`/`ProcessingEndTime` window; explain small rounding or scheduler differences.
5. Label Cost Explorer values as estimated unblended costs and distinguish exact execution-tag totals from broader pipeline-name tag cross-checks. Do not call SageMaker Processing charges EC2 charges merely because the compute is EC2-backed.
6. Use a calculation tool for all subtotals, deltas, and ratios. Append the cost evidence after the existing note text with a targeted patch, then read the note back and verify that the original prose is unchanged.

## Common pitfalls

- Using the newest execution without checking its status or environment.
- Reading only the first CloudWatch page and reporting incomplete epoch statistics.
- Treating a negative/custom loss as an error or converting it to an accuracy claim.
- Reporting validation/test quality when the logs only prove validation batches ran.
- Claiming production readiness merely because the PRD pipeline succeeded.
- Rewriting the whole Markdown note and accidentally changing existing email text or frontmatter.
