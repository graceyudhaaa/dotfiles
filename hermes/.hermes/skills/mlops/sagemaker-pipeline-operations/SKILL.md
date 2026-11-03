---
name: sagemaker-pipeline-operations
description: "Use when operating SageMaker pipeline definitions."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [mlops, sagemaker, pipelines, deployment, arguments, verification]
    related_skills: [pipeline-local-reproduction, project-reconnaissance, systematic-debugging]
---

# SageMaker Pipeline Operations

## Purpose

Use this skill for SageMaker Pipeline definition construction, upsert, and execution. Keep definition generation, publication, and execution as separate, explicitly verified phases. A local script or task-level test does not prove that the published SageMaker definition is correct.

## Required workflow

1. Inspect the repository's environment/config mapping, pipeline name, region, processor command, and every `ContainerArguments` source.
2. Render or inspect the argument list offline before making a cloud call. Assert that no argument is `None` or `""` and that optional flags are omitted as pairs when their configuration is unset.
3. Run focused regression tests, compile/static checks, and `git diff --check`.
4. Upsert the corrected definition explicitly. Record the pipeline name, region, and resulting definition/update response.
5. Read back the published definition or describe the pipeline to verify that the intended argument contract is present.
6. Start a new execution only after the read-back is correct, then inspect its ARN/status separately from the upsert result.

Keep `ENV=dev`/STG and production names, regions, roles, and schedules explicit. Never infer successful execution from successful Python import, definition rendering, or upsert alone.

## Runtime snapshot drift and side-effect gates

When a SageMaker step compares current data with persisted history, inspect the actual objects in the affected environment—not just the reader code or a successful STG run. Compare exact object keys/dates, row counts, and schemas for current and prior production artifacts against STG, then trace the producer and consumer versions. Distinguish a missing prior object from a present but incompatible legacy schema; do not fabricate identity keys or silently skip reconciliation.

Catch only the provider's specific not-found response. Propagate access, transport, parse, and other service errors. If a missing baseline could turn a delta into a full-user resend or another broad external mutation, fail before constructing/calling the outbound client. Bootstrap must be an explicit, reviewed operator choice, not an implicit fallback. Tests should cover missing history, incompatible history, valid history, and—where relevant—that no side-effecting client is called on unsafe state.

Keep source-code remediation distinct from production data recovery. Never copy a STG snapshot into production or replay a production execution as an unrequested shortcut. Do not report the production issue as resolved until compatible target-environment history is restored/generated and the intended workflow has been safely validated. See `references/stateful-history-drift.md` for a reusable evidence and recovery checklist.

## Schedule toggles and explicit pipeline actions

When a pipeline needs a per-environment schedule toggle, inspect the repository's config key (commonly `is_schedule`) and environment mapping (including CI variables); do not assume `stg` is a supported config environment when CI maps STG to `dev`. Keep scheduling separate from immediate execution: expose explicit actions such as `upsert`, `upsert-and-start`, and `upsert-and-schedule`. The schedule toggle controls whether the schedule action is valid/attached; it must not silently decide whether an invocation starts a run. Preserve a legacy no-argument action only when existing CI relies on it, and make CI's selected action explicit if defaults change.

Before giving invocation guidance, inspect the module path, parser, default action, and each action's side effects. If the user asks for the repository's Python-module command, answer at that interface rather than substituting AWS CLI. Do not invent CLI arguments or environment overrides; verify them against the actual parser/config loader, and avoid repeating an unrelated environment-variable prefix when it is not needed to answer. Distinguish pipeline upsert, schedule registration, and an immediate execution in the final command guidance.

For domain behavior modes (for example, delta versus full synchronization), do not assume the lifecycle action selects the mode. Trace the active environment's config value through pipeline argument construction to the job parser and selector. Report the configured mode separately from available modes, and explain checkpoint/fallback semantics when they affect comparisons. Recommend a runtime override only if the parser/config loader supports it; otherwise state that the configuration must be changed and the definition upserted before starting the execution.

Preserve the intended cron/time-zone contract and document that EventBridge cron is UTC. Add offline regression coverage for action ordering and ensure `upsert` does not start or schedule, `upsert-and-start` starts after upsert, and the schedule action attaches its stable-named `PipelineSchedule` without an immediate run. If the module has import-time AWS calls, test a pure action dispatcher with injected fakes rather than importing it normally. A local config change does not alter an existing pipeline/schedule until an explicit upsert; execution and deployment remain separately verified.

## Optional `ContainerArguments` contract

SageMaker rejects null or empty strings in `ContainerArguments` and `ContainerEntrypoint` before a processing job starts. This common anti-pattern is invalid:

```python
arguments = ["--required", required_value, "--optional", optional_value]
# optional_value == "" or None -> CreateProcessingJob validation failure
```

Build required arguments first and append an optional flag/value pair only when configured:

```python
arguments = ["--required", required_value]
if optional_value:
    arguments.extend(["--optional", optional_value])
```

Do not pass the flag without its value, do not pass an empty placeholder, and do not rely on the task parser's default to sanitize a value that SageMaker rejects before the container launches.

## Testing contract

Add a focused offline test at the pipeline-definition boundary with both cases:

- default/empty configuration: the optional flag and value are absent, and every rendered argument is non-empty;
- configured value: the flag and value are present in the intended order.

If the pipeline module performs import-time AWS calls, extract a pure argument-builder helper or test the construction seam with fakes rather than importing the deployment module directly. Keep task-level dry runs separate: they validate payload generation and no-publish behavior, not SageMaker `ContainerArguments` validation.

## Model Registry evaluation metric visibility and failed registrations

When a metric is absent from SageMaker Model Registry's Evaluation view, trace the full persistence-to-presentation path before concluding that evaluation did not run: postprocessing output/artifact, registration-step input and status, `log_metrics` payload, model package's `ModelQuality.Statistics.S3Uri`, and the JSON's UI-facing metric projection. A nested validation object can be correctly persisted in the raw event payload yet be invisible in the Evaluation table when the client projects only top-level numeric scalars into `regression_metrics`. `NaN` in a standard-deviation column may be a client-populated placeholder; inspect the actual artifact schema before interpreting it as a failed validation.

Keep two failures distinct: (1) the registered package contains validation only in a nested/raw section, so the UI projection omits it; (2) a newer pipeline run fails in registration, so it creates no new package at all. Inspect the latest package creation time as well as the latest execution. A validation result with `success=false` is not itself proof that registration should be skipped; check whether the registration contract rejects false or whether an earlier input/load failure prevented logging.

For the read-only investigation sequence, projection contract, and repeated monthly artifact-prefix trap, see `references/registry-metric-visibility.md`.

## Model-page data-quality metrics with a training reference

When adding inference-time quality scores that use training data as a reference, keep the evaluation population and reference population distinct: score inference predictions, derive category-specific baselines from the training output, and do not calculate the outlier rate on the training rows themselves. Pass the training output from the preprocessing step into postprocessing as an explicit `ProcessingInput` and CLI path; test the pipeline graph wiring as well as the pure metric function.

For UI-facing percentage scores, emit proportions in `[0, 1]` (not percentages in `[0, 100]`), validate the range before registration, and project top-level numeric scalars into the registry metrics payload. Preserve raw counts and threshold/sample details in the detailed validation artifact, but do not confuse those diagnostics with the normalized scores. For model-specific IQR scoring, group training target values and inference predictions by the same category key, use training-derived Tukey fences, and make missing-category baselines explicit rather than silently substituting an unrelated threshold.

See `references/inference-data-validation-metrics.md` for the end-to-end data-flow and test checklist.

## Processing output and S3 artifact diagnosis

When expected artifacts are absent from S3, distinguish a wrong destination from a failed step or a permissions failure. Resolve the actual environment and deployed pipeline revision; map every declared `ProcessingOutput`/`TrainingStep` output from its local source path to its effective S3 URI; inspect the execution's first failing step and its job logs; verify that the script creates and populates every declared local output path before exit; and check the job's execution role for write access to the exact bucket/prefix and any KMS key. SageMaker performs managed output transfer from declared output paths; do not infer successful upload from a passing static test or a successful pipeline-definition upsert. Label source-level suspicions as hypotheses until confirmed by execution evidence.

See `references/processing-output-diagnosis.md` for a reusable step-by-step checklist. For routing changes that must affect only one pipeline while preserving shared consumers, use `references/sagemaker-output-routing.md`.

## Troubleshooting sequence

For `CreateProcessingJob` errors mentioning `ContainerArguments`:

1. Read the reported index and map it to the rendered list.
2. Trace the value to its configuration key; empty optional settings are the leading cause.
3. Confirm whether the published pipeline still contains the old argument list—local source changes do not mutate a published definition.
4. Patch construction to omit the complete optional pair, add the regression test, and rerun offline checks.
5. Re-upsert, read back the definition, and start a fresh execution.

See `references/sagemaker-container-arguments.md` for a compact failure signature, safe construction pattern, and verification checklist.
