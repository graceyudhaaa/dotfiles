---
name: cloud-ml-cost-estimation
description: "Use when estimating cloud costs for ML pipelines."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [cloud-costs, aws, sagemaker, s3, mlops, cost-estimation]
    related_skills: [sagemaker-pipeline-operations, training-runtime-estimation]
---

# Cloud ML Cost Estimation

## Purpose

Estimate costs attributable to a planned or completed ML-pipeline run using live cloud state, source/config evidence, service-specific pricing, and explicit retention assumptions. Keep forecast, measured charge, and account-level context distinct. A pipeline estimate is not complete if it silently excludes major services or ongoing retained storage.

## Required workflow

1. Define scope before querying billing:
   - Identify environment, account/profile, region, pipeline/run window, and resource scope (for example, a specific S3 prefix).
   - State whether the user wants a marginal per-run estimate, monthly recurring cost, historical actual, or whole-pipeline estimate.
   - Separate included services from excluded ones; do not label an S3-only estimate as total retraining cost.
2. Verify configuration and execution shape:
   - Inspect the selected environment's configuration and the pipeline/task source to trace input/output URIs, instance types, processing steps, retries, run keys, and output naming/partition rules.
   - Check the schedule or requested run date when date-based partitions affect overwrites versus new retained data.
   - Use a recent successful comparable execution for run-size/runtime proxies; label it as a proxy, not a guarantee.
3. Gather live AWS evidence read-only:
   - Verify caller account and region without exposing credentials.
   - For S3, list all current objects under the exact prefix with pagination; programmatically sum bytes/counts and group by relevant subprefix and storage class. Do not rely on a single page or a long unfiltered listing.
   - Inspect bucket versioning and lifecycle rules. Distinguish current objects, noncurrent versions, and lifecycle expiration; do not assume overwrites remove prior versions or that current objects expire.
   - For historical costs, use Cost Explorer with exact execution/resource tags where available. Account/service/usage-type totals are context only and do not prove the cost of a particular prefix or run.
4. Build the marginal storage/request model:
   - Classify each write as overwriteable stable output, new date-partitioned archive, immutable run-scoped output, or temporary output that is deleted.
   - Determine which keys a run will replace and which it will add. Compute added retained bytes from only the new durable copies, not by charging the existing prefix total to each run.
   - Include request counts when they can be grounded from code or logs. Estimate PUT/COPY/POST/LIST and GET/other requests separately using the regional rates; label uncertain request counts and keep the amount distinct from storage.
   - For S3-to-compute transfers, verify source and consumer regions before including data-transfer charges. Do not conflate a cross-region model/API call with S3 transfer.
5. Price with a published regional source:
   - Prefer AWS Price List API products for the exact location and usage type; extract the matching storage class, operation, tier, unit, and USD rate. Confirm the product matches the requested service/operation rather than selecting a similarly named rate.
   - S3 pricing uses GB-month and is tiered. State the candidate marginal rate(s) if the account's aggregate tier position cannot be established for that resource. Use decimal GB (bytes / 1,000,000,000) for GB-based list prices and identify GiB separately (bytes / 1,073,741,824).
   - For byte-hour charges, calculate prorated storage from the expected retention period; for a full-month recurring view, multiply decimal GB by USD/GB-month. Keep request charges one-time and storage charges recurring.
6. Verify the arithmetic with a calculator/tool and report an auditable result:
   - Show measured inputs, assumptions, formulas, and the resulting per-run incremental cost and ongoing monthly cost.
   - Give a range when tier, run volume, retention, or overwrite behavior is uncertain; identify the main uncertainty rather than hiding it in a point estimate.
   - Report existing-prefix baseline and post-run total only when useful, and label those as total prefix storage rather than run-only cost.
   - State exclusions such as SageMaker compute, Redshift, Bedrock, data transfer, output outside the requested prefix, taxes, discounts, or credits.

## S3 calculation patterns

For newly retained bytes `B`, decimal GB `G = B / 1e9`, and regional Standard storage price `p` USD/GB-month:

```text
full-month incremental storage = G * p
request cost = PUT_count / 1000 * PUT_price_per_1000
             + GET_count / 1000 * GET_price_per_1000
post-run prefix bytes = current_prefix_bytes + B
```

When only a fraction `d` of a billing month is expected to retain the new data, a first-order prorated estimate is:

```text
prorated storage ≈ G * p * d
```

Use actual start/delete timing and byte-hour rules for a billing-grade estimate.

## Reporting template

```text
Scope: [environment, region, resource prefix, run date]
Estimate type: [marginal run / recurring storage / historical actual]
Observed comparable output: [bytes, period, source]
New durable copies: [overwrites vs added archive/run-scoped keys]
Added storage: [decimal GB and GiB]
Regional rate: [source, tier range]
Incremental storage: [USD/full month and, if relevant, prorated period]
Requests: [count basis and estimated one-time USD]
Current/post-run prefix baseline: [optional]
Excluded: [compute, data services, transfer, other]
Confidence/uncertainties: [retention, tier, volume, date partition]
```

## Pitfalls

- Do not use total bucket or account S3 spend as if it were attributable to one prefix or execution.
- Do not multiply the current prefix size by a per-run estimate; model overwrite, archive, and immutable keys separately.
- Do not treat a successful pipeline start or config as evidence of a successful billable run; read execution/job status and cost tags independently.
- Do not mix decimal GB with GiB, GB-month with byte-hours, or recurring storage with one-time requests.
- A newly written monthly archive and immutable run copy may both be retained; a stable `recent/` key may only be overwritten. Trace the code and versioning configuration before asserting this.
- Keep historical measured charges and future estimates in separate sections, especially when documenting results for stakeholders.

For a worked S3-prefix forecast with same-month versus new-month archive behavior, see `references/s3-prefix-estimation-case.md`.
