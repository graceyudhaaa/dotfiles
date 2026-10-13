# SageMaker output-routing fixes scoped to one pipeline

Use this when a reported S3 destination belongs to a pipeline family with multiple producers (for example, retraining, batch inference, and monitoring) or when output configuration is shared across them.

## Trace the exact producer before editing

1. Identify the pipeline/step named by the request; do not decide ownership from a matching bucket string or from whichever pipeline is easiest to inspect.
2. Trace the actual output contract end to end:
   - pipeline step and its `ProcessingOutput`/equivalent destination;
   - the step's mounted local output directory;
   - the task's directory/key layout beneath that root;
   - the environment-specific configuration and any parameter/env override;
   - every other consumer of a candidate shared setting.
3. Derive the final S3 prefix as `ProcessingOutput.destination` plus the relative paths emitted below `ProcessingOutput.source`. A bucket root and a full partition prefix are not interchangeable: if the task writes `200/v1/YYYY_MM/...`, use the bucket root as the destination, not a destination that already includes `200/v1`.
4. Resolve configuration under the actual STG/PRD environment selection. Keep source-config defaults distinct from runtime overrides, and state when no live execution parameter or S3 object was inspected.

## Preserve pipeline ownership boundaries

- If the desired change is only for retraining, do not change monitoring or batch-inference behavior to obtain the new path.
- Before editing a shared `INFERENCE.output_bucket`-style value, find all consumers. Prefer a retraining-specific configuration key consumed only by the retraining graph when the other pipeline's prefix must remain stable.
- Set the new STG value explicitly and preserve PRD behavior unless the request says otherwise. If configuration has multiple maintained representations (such as TOML and YAML), keep the relevant values aligned without changing unrelated runtime outputs.
- Verify the diff contains no source changes in the excluded pipeline and assert in tests that unaffected consumers still retain their previous destination.

## Test and evidence sequence

1. Add/update a focused pipeline contract test first. Assert the retraining step reads the scoped setting and passes it as the declared destination; assert environment values and unaffected shared outputs separately.
2. Run the focused test before implementation and confirm it fails for the missing/wrong route. Implement the narrow change, then rerun the focused test.
3. Resolve STG and PRD settings using the project's real config loader, run the broader relevant test suite, lint and type checks, and inspect `git diff --check` plus the complete changed-file list.
4. Report configured path and executed/uploaded path separately. A passing local test or a generated pipeline definition does not prove SageMaker ran or that an object exists in S3. Claim live upload only after observing the execution and reading back the expected target.

## Prefix example

If the postprocessing task writes beneath `200/v1/YYYY_MM/` and the retraining step's output destination is `s3://<stg-bucket>/`, the resulting prefix is `s3://<stg-bucket>/200/v1/YYYY_MM/`. Keep month selection in the task's existing partition logic unless the request explicitly asks to change it.