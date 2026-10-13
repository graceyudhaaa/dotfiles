# SageMaker Registry metric visibility and registration diagnosis

Use this when a model's metrics appear in SageMaker Model Registry but data-quality/data-validation results do not appear in the Evaluation table, or when a newer retraining execution produces no new package.

## Trace the persistence-to-UI path

Verify each boundary independently, using read-only cloud calls unless a change is explicitly requested:

1. Confirm the postprocessing step status and whether its validation artifact exists at the declared ProcessingOutput URI. Inspect only the summary fields needed (success, counts, suite/check names); do not dump sensitive row samples.
2. Inspect the registration step status, failure reason, ProcessingJob ARN, rendered arguments, and mounted ProcessingInput locations. If the step failed, read its CloudWatch ProcessingJobs log stream to get the Python exception; a pipeline-level `AlgorithmError` alone is often only a wrapper.
3. For the latest registered package, read `ModelPackageArn`, `CreationTime`, `CustomerMetadataProperties`, and `ModelMetrics.ModelQuality.Statistics.S3Uri`. The registry view is tied to a package and its referenced metrics artifact; an execution that failed before registration cannot update the existing package's Evaluation view.
4. Read the referenced S3 JSON and compare its raw event payload (for example `training.data_validation`) with its UI-facing projection (commonly `regression_metrics`). A nested object can be present in the artifact but absent from the table.
5. Compare the latest execution timestamp/status with the latest package creation timestamp. Do not infer that the screen represents the most recent run merely because a recent execution exists.

In the loaded Scarlet SageMaker client implementation examined during this investigation, `_update_s3_metrics` preserves each event's full payload under an event-type key, but builds `regression_metrics` only from top-level `int`/`float` values. Nested dictionaries are skipped. The client uses an entry shaped like `{"value": ..., "standard_deviation": "NaN"}` for projected scalars; that literal NaN is a placeholder, not evidence about validation success. Re-check the deployed library version/source before relying on this exact projection contract.

If validation should appear as rows in the Evaluation view, retain the complete validation document while also explicitly projecting a small, stable set of top-level scalar fields (for example a 0/1 success indicator, rows checked, anomaly count/rate, and violation counts). Ensure the target client accepts the chosen scalar types. A structured JSON artifact alone may remain available in S3 without becoming a UI metric.

When implementing ticket-defined quality metrics, translate each definition into its numerator/denominator, evaluated population, scale/unit, direction (higher- or lower-is-better), and empty-data behavior before coding; a name such as “score” is not enough to infer semantics. Keep a compact aggregate scalar projection for the Evaluation table and preserve detailed per-category/by-model breakdowns in the structured artifact. Emit per-category scalar rows only when their cardinality and metric-name constraints are acceptable, and test that both the UI scalars and detailed payload survive registration serialization.

For persistent date-partitioned outputs such as `<root>/<year>/<month>/metrics.json`, resolve periods numerically as `(year, month)` tuples rather than lexicographically (which can order month `10` before `9`). Select exactly one file from the newest valid period and fail clearly if that period itself contains duplicates; cover prior/current periods and duplicate-current-period cases in tests.

## Repeated output prefixes and ambiguous recursive discovery

A ProcessingInput mounted from a shared, persistent S3 output prefix may include artifacts from prior runs or months. If a consumer recursively searches for a single `metrics.json`, a previously valid unique-match assumption can fail on the next run. Inspect the exact listed S3 keys, their date/version partitions, and the producer's output contract. Resolve the current run's metrics through an explicit manifest, an execution-scoped prefix, or an unambiguous current partition; do not arbitrarily select the first recursive match. Add a regression fixture containing both current and prior partitions and assert that the intended current-run file is selected.

When the registration step fails on metrics discovery, determine whether postprocessing already succeeded and whether its validation artifact was written. The existence of that artifact does not prove it was registered. Likewise, a validation `success=false` should not be confused with an exception unless the registration code explicitly gates on that value.

## Evidence summary pattern

Report separately:

- artifact produced or absent;
- registration step succeeded or failed, with the exact failure boundary;
- whether a new package was created;
- whether validation is present in raw S3 metrics JSON;
- whether validation is projected into UI-facing scalar metric fields;
- meaning of any NaN/empty display columns from the actual client schema.

Keep deployed-source/version evidence separate from local checkout evidence. A local fix, successful offline test, or successful postprocessing step does not prove that a new registry package or Evaluation view has been updated.