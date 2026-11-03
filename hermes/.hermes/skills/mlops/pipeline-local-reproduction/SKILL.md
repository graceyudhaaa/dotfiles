---
name: pipeline-local-reproduction
description: "Use when reproducing cloud ML pipelines locally. Rebuild."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [mlops, pipelines, local-reproduction, sagemaker, training, artifacts]
---

# Local Reproduction of Cloud ML Pipelines

## Purpose

Use this skill to make a cloud-orchestrated ML pipeline executable and inspectable on a developer machine. The goal is not merely to load the pipeline's published artifacts; it is to rebuild the inputs and exercise the same logical task sequence locally, while preventing accidental publication, deployment, or job submission.

## Core rule

Reproduce the graph at task boundaries, not by invoking the cloud pipeline-definition function. A SageMaker pipeline constructor generally builds a graph rather than executing the task code. Identify the production stages and call their reusable task-level functions in the same order.

Typical sequence:

```text
extract/source data
  -> materialize local input data
  -> generate derived artifacts/embeddings
  -> refit transformers on those local inputs
  -> train locally
  -> export and inspect final artifacts
```

## Safe defaults and side-effect boundary

Before implementation, make every external or expensive action explicit and disabled by default:

- Redshift/database reads: opt-in.
- Bedrock or other billable model calls: opt-in.
- S3 upload/publication: disabled in the local path.
- SageMaker pipeline/job submission or upsert: disabled.
- Deployment: disabled.
- Git commit/push: never implicit.

Write generated files beneath a clearly named local root such as `experiments/data/<env>/local-pipeline/`. Pass `None` or an equivalent no-uploader dependency where task APIs support dependency injection. Do not use a full `s3://` URI where a local path is required.

## Implementation workflow

1. Inspect the production graph and enumerate its actual task order.
2. Read each task's signature, input/output contract, and import behavior.
3. Find import-time cloud clients, S3 reads, uploads, environment lookups, and global execution. Extract reusable logic into a callable helper instead of importing a task with side effects.
4. Define a local directory contract for source data, manifests, derived arrays, refitted transformers, checkpoints, and exported models.
5. Add a local orchestration notebook or script with opt-in flags and bounded training controls.
6. Recreate source and derived artifacts from live read-only inputs where required; do not start from the already-published manifest, embedding arrays, or default transformer artifacts when the purpose is to validate upstream construction.
7. Refit transformers before training. Preserve categorical vocabulary order whenever encoded feature indexes are part of the model contract.
8. Run focused tests for each new seam, then syntax/lint/type checks, then execute the smallest local end-to-end path available.
9. Verify that every ID referenced by training data is covered by generated embedding keys before transformation. Fail with a useful report of missing IDs rather than a deep `KeyError`.
10. Verify output files and manifests locally. Report unexecuted live stages honestly; do not imply that a disabled STG/Bedrock run was validated.

## Data and vocabulary correctness

For category migration/refitting:

- Keep the canonical category order stable; OneHotEncoder indexes depend on it.
- Normalize display names and legacy slugs before fitting.
- Route missing, blank, and unknown values to one explicit canonical bucket, conventionally `Unknown`.
- Test self-mappings and special values explicitly; a valid category must not be accidentally mapped to `Unknown`.
- Avoid eager fallback expressions such as `mapping.get(value, mapping["Unknown"])` when the fallback key may be absent or differently cased: Python evaluates the fallback first. Use an explicit lookup followed by a fallback.
- Guard statistical fitting against genuinely empty populations with a documented neutral fallback or an explicit, actionable error.

## Production snapshot mismatch investigation

When two production pipeline steps fail against dated artifacts and STG/dev succeeds, compare the exact objects consumed by each environment before changing code. Confirm the effective environment-to-prefix mapping from runtime config, then use read-only `head-object`/listing checks and download only the exact current, prior, and fallback S3 keys required to a temporary local directory. Inspect headers, row counts, required identity fields, key timestamps, and object presence without printing user rows. Compare the same dates and logical datasets across PRD and STG/dev; a matching pipeline name or image does not prove matching history.

Build a local repro that calls the production pure selector/transform with those exact downloaded snapshots. Classify missing history separately from an existing but incompatible schema and from non-not-found S3 failures. Catch only confirmed missing-key errors; a missing MoEngage baseline may select a full resend, while an incompatible Polaris baseline may make removal deltas impossible. Never infer a category identity from a legacy row that lacks it, and do not treat add-only output as equivalent to a full add/remove sync. Require a compatible regenerated/restored baseline before live retry, or pause for an explicit owner decision. Keep local production data temporary and delete it after verification. See `references/production-snapshot-differential-debugging.md` for the evidence checklist and safe repro pattern.

## Retryable scheduled pipeline continuation

When a pipeline can fail after expensive upstream stages, keep the complete graph in every scheduled execution; do not use a config-time `use_existing_artifacts` switch that permanently publishes a shortened graph. Give each execution a stable run-window key. Make expensive upstream tasks restore-or-execute: on the same run key, validate an immutable success checkpoint and restore its outputs; on a new run key or invalid/missing checkpoint, execute normally. Publish a checkpoint only after every referenced output exists, passes structural validation, and the checkpoint is read back successfully. Keep mutable `recent/` and monthly archive aliases separate from immutable run-specific recovery paths. Distinguish partial extraction resume from whole-step continuation: an extraction progress manifest can resume a task's internal chunk loop, while a step checkpoint allows a new pipeline execution to reuse a completed task. Test the sequence `run A: extract -> embed -> failure; retry A: restore extract -> restore embed -> rerun failure stage; run B: extract -> embed` with fakes before live execution.

See `references/retryable-sagemaker-pipeline-continuation.md` for the run-key, checkpoint, restore-or-execute, and verification contract.

## Testing and verification

Use a red/green test at each seam:

- extraction writes expected local parquet/schema;
- embedding generation creates `keys.npy` and `embeddings.npy` with matching coverage and dimensions;
- refitting consumes local paths and emits transformers/manifests;
- training consumes the refitted artifacts;
- ONNX export emits loadable files and a final manifest.

Keep checks separate and report them separately: focused regression tests, broader tests, Ruff lint, and type checking. If a broader failure is unrelated, identify the exact test and preserve it as a known limitation rather than hiding it or changing unrelated behavior.

## Common pitfalls

- Calling the SageMaker pipeline-definition module and expecting local execution.
- Downloading a published S3 manifest/embedding artifact while claiming to validate data construction.
- Importing an embedding task that performs work at module import time.
- Fitting on a sample whose ad IDs are absent from the embedding artifact, or filtering only the fit sample while leaving later training rows uncovered.
- Treating a base transformer JSON as something refitting can create from nothing; distinguish architecture/configuration bootstrap from fitting learned statistics.
- Silently swallowing conversion errors and producing empty arrays that fail later inside `RobustScaler` or another estimator.
- Enabling live STG or Bedrock execution before readiness is explicitly confirmed.

## Reference

See `references/local-stg-retraining-reproduction.md` for the concrete stage contracts, directory layout, and failure modes from a validated local-reproduction implementation.
