# SageMaker retraining resume workflow

Use this for a failed SageMaker Pipeline retraining execution with repository-level S3 checkpoints.

## 1. Inspect before mutating

```bash
aws sagemaker list-pipeline-executions \
  --pipeline-name <pipeline> \
  --sort-order Descending \
  --max-results 10

aws sagemaker describe-pipeline-execution \
  --pipeline-execution-arn <execution-arn>

aws sagemaker list-pipeline-execution-steps \
  --pipeline-execution-arn <execution-arn>
```

Record the failed step, succeeded upstream steps, and the exact pipeline version/definition. A failed execution is not resumable in place.

## 2. Recover and validate the stable run key

Read the checkpoint locations from the repository's checkpoint helper. For Gandalf-style contracts:

```text
s3://<root>/retraining/runs/<run_key>/checkpoints/<step>.json
```

Read the checkpoint and require:

- `run_key` matches the intended retry key exactly.
- `step` matches the task name.
- `status` is `SUCCEEDED`.
- Every URI in `outputs` exists and remains readable.

For a known execution, recover the run key from checkpoint JSON or execution parameters rather than using `auto`.

## 3. Verify the failed input contract

For an S3 404, check the exact bucket/key with `head-object`. Check both the URI passed in `job_arguments` and any broad `ProcessingInput` prefix. A mounted prefix does not create a missing object, and a successful upstream ProcessingOutput does not prove that separately constructed sibling URIs exist. Fix/provision the object or publish a corrected pipeline definition before retrying.

## 4. Start a checkpoint-aware retry

Use the repository entrypoint with the already-published definition:

```bash
ENV=prd uv run python -m pipelines.retraining.pipeline \
  start \
  --resume-from-archive \
  --run-key <exact-run-key>
```

This creates a new execution. It should restore successful upstream retrieval/embedding checkpoints and rerun the failed step plus downstream steps. Do not use `upsert-and-start` unless a source/configuration change has been reviewed and publishing the new definition is explicitly authorized.

## 5. Verify the new execution

Immediately record the new execution ARN and inspect its step statuses. Confirm that upstream steps report checkpoint restoration in logs and that the failed step is running with the corrected input URI. Check the final pipeline status; checkpoint existence alone is not evidence that retraining, model export, or publication succeeded.

## Gandalf incident pattern

A refit step used `default_ad_transformer.json` and `default_user_transformer.json` under `retraining/artifacts/`, but the objects were absent while older model transformer objects existed under `models/ads/` and `models/users/`. The correct response was to verify both paths, repair the input contract, and then retry with the original stable run key—not to restart the 90-day extraction with a new key. This is an example of the general path-contract check, not a requirement to copy production artifacts into a new prefix without reviewing compatibility.
