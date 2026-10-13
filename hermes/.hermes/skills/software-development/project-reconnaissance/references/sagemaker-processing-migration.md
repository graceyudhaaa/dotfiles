# SageMaker TrainingStep to ProcessingStep migration

Use this reference when a pipeline step currently runs through a SageMaker TrainingJob but must run as a ProcessingJob while preserving the graph and downstream artifacts.

## Contract differences

TrainingJob commonly supplies:

- `/opt/ml/input/data/<channel>` input mounts.
- `SM_MODEL_DIR` and automatic model artifact packaging.
- `TrainingStep.properties.ModelArtifacts.S3ModelArtifacts` for downstream steps.

ProcessingJob requires explicit equivalents:

- `ProcessingInput(destination=...)` for every channel.
- A stable output directory such as `/opt/ml/processing/output/model`.
- `ProcessingOutput(output_name="model_output", source=..., destination=...)`.
- Downstream reference:

```python
retrain_model_step.properties.ProcessingOutputConfig.Outputs[
    "model_output"
].S3Output.S3Uri
```

Use environment variables or a pure path helper so the trainer does not hard-code TrainingJob paths. Write the manifest checkpoint field as a validated relative filename/path under the output root; never require the downstream processor to reconstruct `/opt/ml/model/...`.

## Graph-preservation checklist

The migration is complete only when offline tests assert all of the following:

1. Step names and order are unchanged.
2. Existing `depends_on` relationships are unchanged.
3. Existing run-key and resume parameters remain present.
4. Existing upstream S3 sources are used for `ads_embedding` and refitted artifacts.
5. Retraining uses the intended custom image, role, VPC/network configuration, and instance type.
6. Retraining has a named model `ProcessingOutput`.
7. Export consumes that output and still writes the same final artifact destinations.
8. No `ModelArtifacts.S3ModelArtifacts` reference remains.
9. `use_existing_artifacts` and partial-extraction resume behavior are not changed accidentally.

## Availability verification

A regional EC2 instance offering is necessary but not sufficient for a SageMaker Processing job. Before execution, record:

```bash
export AWS_REGION=ap-southeast-1
aws sts get-caller-identity
aws ec2 describe-instance-type-offerings \
  --region "$AWS_REGION" \
  --location-type region \
  --filters Name=instance-type,Values=ml.c5.2xlarge \
  --query 'InstanceTypeOfferings[].{InstanceType:InstanceType,Location:Location}' \
  --output table
aws service-quotas list-service-quotas \
  --service-code sagemaker \
  --region "$AWS_REGION" \
  --query 'Quotas[?contains(QuotaName, `Processing`)].{Name:QuotaName,Code:QuotaCode,Value:Value}' \
  --output table
```

Treat these as read-only readiness evidence. The final proof is an explicitly approved bounded STG Processing execution with the built image digest, intended role/VPC, input/output S3 paths, and a verified output manifest/checkpoint. Do not silently substitute a different instance family when the candidate is unavailable; record the account/region error and obtain approval for a fallback.

## Native crash warning

Changing TrainingJob to ProcessingJob does not inherently fix SIGSEGV. Both launchers wait for the user process and fail on exit code 139. If the crash occurs after checkpoint/manifest writes, validate and load the artifacts, then inspect native teardown independently: PyArrow S3 filesystem finalization, DataLoader worker shutdown, PyTorch/CUDA/OpenMP/BLAS destructors, and dependency ABI skew. Keep `TRAIN_NUM_WORKERS=0` for the first smoke run and pin/print native package versions. Do not treat an application log such as `Training job completed successfully` as authoritative; the process return code is authoritative.
