# ASRE (ADMO SRE) Request-Ticket Pattern

Validated conventions for drafting access/resource-request tickets against the ASRE Jira board (project key `ASRE`, "ADMO SRE", software project). Example tickets that established the pattern: ASRE-1183 (Grant SageMaker Access and Resources for SkyNet Model Training) and ASRE-1323 (Create S3 Buckets and IAM Role).

## Board facts

- Project key: `ASRE`. Cloud ID: `310d0a8c-2a75-4afe-9563-2467bb27ce17` (astradigitalmobil.atlassian.net).
- Issue types available: Task (id 10242), Bug (10243), Epic (10244), Sub-task (10245). Use **Task** for access/resource requests; use Bug only for actual defects.
- Convention on prior request tickets: priority Medium, label `REQUEST`, no assignee (SRE triages), status starts at To Do.
- Similar tickets can be found via Rovo search: `Grant SageMaker Access`, `Create S3 Buckets and IAM Role`, `Copy IAM Role for SageMaker`.

## Description shape (markdown, as stored in Jira)

```
# Business Context

* Why is this needed (current state, what is blocked, impact).

# Technical Requirements

* **Resource/role to change:** <exact IAM role / bucket / service name>
* **Permission/action requested:** <e.g. bedrock:Converse and bedrock:InvokeModel on <ARN or scoped resource>>
* **Details:** exact identifiers, region, instance types, script names.

**Additional Details:**
* Repo path / branch / script location for reference.
```

Keep the ask single-owner: if a code change is ALSO required for the fix to work, state it as a follow-up or separate ticket rather than mixing it into the SRE ask.

## Playstore-review pipeline specifics (for SageMaker/Bedrock asks)

- Pipeline: `code/playstore-review`, branch `DWH-5736/playstore-review-sagemaker-pipeline`.
- Processing step: `pipelines/pipeline.py` → `ClassifyReviews` step runs `pipelines/tasks/classify_reviews.py`.
- Bedrock client: `playstore_review/models/nova.py` → `NovaLLM.get_response` → `client.converse(modelId=...)`; `model_id` comes from model config (`prepare_llm_input`).
- SageMaker execution role ARN is resolved at pipeline build time from Secrets Manager secret `scarlet-agent-secrets` (region `ap-southeast-1`).
- Output prefix: `s3://scarlet-mlops/playstore-review`.

## Recurring Bedrock gotcha

`Invocation of model ID <model> with on-demand throughput isn't supported. Retry your request with the ID or ARN of an inference profile that contains this model.`

- Some Bedrock models (e.g. `amazon.nova-pro-v1:0`) cannot be invoked on-demand with the raw model ID via `Converse`; the call must use an inference profile ID/ARN.
- This is BOTH a role-permission ask (allow `bedrock:Converse`/`bedrock:InvokeModel` on the inference-profile ARN) AND a code/config change (point `model_id` at the granted profile). Confirm the exact profile ID/ARN with the SRE side before the code change, or the same ValidationException persists.
