# Bedrock model-route diagnosis: Nova Pro in a SageMaker pipeline

## Observed failure pattern

A SageMaker Processing job reached the classification task and failed on the first Bedrock Converse request:

```text
ValidationException: Invocation of model ID amazon.nova-pro-v1:0 with on-demand throughput isn’t supported. Retry your request with the ID or ARN of an inference profile that contains this model.
```

The exception was wrapped by the classifier as a batch failure. The CSV discovery, batching, and model-response parsing were not reached far enough to be the root cause.

## Diagnosis sequence

1. Find the exact `modelId` sent to `bedrock-runtime.converse`, including whether it is a direct model ID or an inference-profile ID/ARN.
2. Find the actual runtime client Region. Do not assume the SageMaker, S3, or pipeline Region is also the model-runtime Region.
3. Check the provider’s current model page for direct/in-region, geo, global, and application-profile availability in that Region.
4. Treat an “on-demand throughput is not supported” response as route/throughput incompatibility. Do not retry unchanged requests or debug prompt/CSV formatting first.
5. Select a route explicitly: a supported direct model Region, an account-supported inference profile, or a different model available in the workload Region.
6. Check IAM permissions for the selected model/profile and document any cross-Region data transfer before deployment.

## Project-specific finding

The reviewed implementation hard-coded `amazon.nova-pro-v1:0` in `ReviewProcessor` and created the Bedrock client using `AWS_DEFAULT_REGION`. The pipeline also uses `AWS_DEFAULT_REGION` for the SageMaker processing environment. A safe change should therefore add separate configuration such as `BEDROCK_MODEL_ID` and `BEDROCK_REGION`, rather than changing the global AWS Region used by the whole job.

## Authoritative source checked

AWS Nova Pro model page:
https://docs.aws.amazon.com/bedrock/latest/userguide/model-card-amazon-nova-pro.html

At review time, the page listed Nova Pro direct in-region availability for `ap-southeast-2` (Sydney) and `ap-southeast-3` (Jakarta), but not `ap-southeast-1` (Singapore). It listed US and EU geo inference profile IDs. Verify the page and account-specific availability again before implementation because provider availability changes.

## Safety boundary

Do not place profile ARNs, role ARNs, credentials, or account-specific identifiers in source control or diagnostic transcripts. Do not run a production pipeline merely to test model-route eligibility; use a minimal authorized probe or provider-console/CLI metadata check first.
