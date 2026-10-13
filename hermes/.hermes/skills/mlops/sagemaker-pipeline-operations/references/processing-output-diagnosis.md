# SageMaker processing output / S3 diagnosis

Use this when a pipeline run appears to have produced no S3 artifacts. The goal is to identify which boundary failed, not to assume an upload bug.

## 1. Confirm what actually ran

- Identify the exact pipeline execution ARN, region, environment, and execution time.
- Verify the published pipeline definition and image revision used by that execution. A local branch or a successful `upsert` does not establish what an older execution ran.
- Record the first failed step and its failure reason; inspect the corresponding Processing or Training job logs before drawing conclusions.

For AWS CLI investigation, use the read-only SageMaker descriptions appropriate to the resource: `describe-pipeline-execution`, `list-pipeline-execution-steps`, and `describe-processing-job` / `describe-training-job`. Avoid printing credentials or unrelated environment data.

## 2. Map the outputs and destinations

For each relevant step, make a table with:

| Step/output | Local source path | Effective S3 URI | Expected files |
|---|---|---|---|

Trace the source path in the step definition to the script argument and the file writes. Resolve environment-specific configuration at runtime; do not rely on a default or a different config file. Check all buckets and prefixes, not only the bucket root: an artifact can be present under a nested prefix or a separate output bucket.

## 3. Check step completion and local output creation

- Confirm whether the container exited successfully. A failed step can prevent downstream steps and expected artifacts.
- Check that each declared output source directory is created before the script writes into it, including less frequently used/metadata outputs.
- Verify that expected files are actually written under the declared source directory (rather than a similarly named or date-partitioned sibling path) before the script exits.
- Inspect write ordering around fallible work such as network calls or external service lookups. Failures before serialization can leave only partial local output.
- Distinguish an absent S3 object from an empty output directory or a failed Processing job; a declared output alone does not create the intended application file.

## 4. Check authorization only after confirming the output URI

Inspect the execution job's actual `RoleArn`. Verify that it can write to the exact `s3://bucket/prefix/` destination (for example, `s3:PutObject`, required multipart operations, and bucket-level permissions if the workflow uses listing). If the bucket enforces SSE-KMS, verify the role and key policy permit encryption. Cross-account bucket policies can also deny the write even when the role's identity policy appears permissive.

## 5. State conclusions at the evidence level

Classify the finding as one of:

- **Wrong location:** objects are expected under a different effective bucket/prefix.
- **Step/script failure:** execution status or logs show the output-producing step did not complete, or source paths/files were not produced.
- **Authorization/encryption:** logs or job metadata show an access/KMS failure for the resolved destination.
- **Unconfirmed:** source suggests a possible issue but execution evidence is unavailable.

Passing config-contract tests validates only the asserted configuration contract. It does not prove that a cloud execution used that configuration, that the script produced local files, or that IAM permitted the upload.
