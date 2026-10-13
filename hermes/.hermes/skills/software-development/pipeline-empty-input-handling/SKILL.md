---
name: pipeline-empty-input-handling
description: "Use when ML pipelines receive empty data. Handle safely."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [pipelines, batch-processing, mlops, empty-data, error-handling, testing]
    related_skills: [test-driven-development, systematic-debugging, project-reconnaissance]
---

# Resilient Empty-Input Handling for Batch and ML Pipelines

## Purpose

Use this skill when a scheduled, batch, SageMaker, or ML inference pipeline can legitimately receive zero rows and should complete without masking genuine upstream failures. The goal is explicit, observable, stage-aware no-op behavior—not a blanket `except Exception`.

## Core workflow

1. Inspect the pipeline graph and identify the exact producer, inference, and reporting/evaluation stages.
2. Trace the exception path from the data-access layer to the task entrypoint. Determine whether the known empty-result exception is wrapped, chained, or represented as an empty dataframe.
3. Write a failing regression test for the desired empty-input behavior before changing production code.
4. Add a separate test proving unrelated exceptions still propagate.
5. Handle the known empty condition at the narrowest pipeline-specific boundary. Avoid changing a shared repository/data-access base class when other pipelines rely on its failure semantics.
6. Materialize the artifacts downstream steps expect, even when they contain zero rows. This prevents a successful upstream no-op from becoming a later missing-file failure.
7. Make downstream inference tasks inspect emptiness before model loading, handoff verification, network calls, or expensive transformations.
8. Make evaluation/reporting tasks skip explicitly when their input artifact is missing or empty, and emit a truthful stage-specific log/print message.
9. Run focused tests first, then compile/syntax checks and the full suite. Report unrelated baseline failures separately; do not expand a hotfix to repair them.
10. Commit the narrowly scoped change on a dedicated hotfix branch and verify the worktree is clean.

## Error-handling rules

- Catch only the known empty-result condition.
- If an exception is wrapped, inspect its explicit cause (`error.__cause__`) or use the project’s documented exception type; do not match arbitrary message text unless unavoidable and tested.
- Re-raise unexpected exceptions unchanged so operational failures remain visible.
- Do not claim success without a concrete artifact or a clearly logged intentional skip.

## Artifact contract

For every early-return path, document and test:

- Which output files are still written.
- Whether they are empty but schema-compatible or intentionally absent.
- Which downstream stages consume them.
- Which stage prints/logs the skip and what exact condition triggered it.

Prefer schema-compatible empty parquet/dataframe outputs when the pipeline graph requires file-based ProcessingInput artifacts. Return before model or external-service setup when no rows can be processed.

## TDD expectations

Use vertical slices:

- RED: test the known empty exception or empty dataframe and verify the test fails for the expected reason.
- GREEN: implement the smallest scoped handling and verify the test passes.
- RED/GREEN: add downstream artifact and early-skip coverage.
- Regression: run existing focused tests and then the full suite.

If a full suite failure is unrelated, capture its exact test names and error class in the delivery report rather than changing unrelated code.

## Verification checklist

- [ ] Dedicated branch created from the intended source branch.
- [ ] Empty-result test failed before implementation.
- [ ] Unexpected-error propagation is covered.
- [ ] Empty artifacts are written with expected names and locations.
- [ ] Inference skips before model/external setup.
- [ ] Evaluation/reporting skips missing or empty inputs.
- [ ] Focused tests pass.
- [ ] Compilation and diff checks pass.
- [ ] Full-suite result and unrelated failures are reported accurately.
- [ ] Commit exists and the worktree is clean.

## Reference

See `references/empty-input-pipeline-hotfix.md` for the validated SageMaker user-inference example, exception-chaining detail, and concrete verification commands.
