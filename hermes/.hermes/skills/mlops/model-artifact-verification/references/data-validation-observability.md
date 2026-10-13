# Data-validation observability at model-registration boundaries

Use this reference when a retraining pipeline must publish data-validation evidence alongside model/training metrics.

## Contract pattern

Keep validation in the producer that owns the dataframe, and publish one JSON artifact under that producer's existing `ProcessingOutput`. The registration step should consume that artifact and merge it under a namespaced key such as `data_validation`; preserve existing scalar training metrics and the model artifact reference.

A durable artifact should contain:

- `success` as a boolean;
- Great Expectations/Scarlet `statistics`, `results`, and `suite_name`;
- domain checks not represented by the expectation suite, such as monotonicity, each with `success` and `violation_count`.

Missing or malformed artifacts should fail registration clearly. A valid failed validation should normally remain observable (`success: false`) without silently changing the registration policy; blocking registration is a separate, explicit policy decision.

## Scarlet MLOps API seam

`scarlet_mlops==0.10.0` exposes `DataValidator`, which wraps Great Expectations and supports chained methods including:

```python
validator = DataValidator(suite_name="motorcycle_pricing_postprocessing")
validator.expect_column_to_exist("predicted_price")
validator.expect_column_values_to_not_be_null("predicted_price")
validator.expect_column_values_to_be_between("predicted_price", min_value=0)
validation = validator.validate(frame)
```

Prefer `json.loads(validation.to_json())` over direct `json.dumps(validation.to_dict())`: Great Expectations results may contain numpy or other non-native values, while Scarlet's `to_json()` is intended to serialize them.

Do not pre-select required columns before validation if missing columns are themselves an expectation. Passing a reduced dataframe can raise a pandas `KeyError` before Great Expectations reports the missing-column result; pass the full producer dataframe and let the validator evaluate the contract.

## Testing pattern

Unit-test the producer helper with a fake `DataValidator` and fake result serializer. Capture the suite name, expectations, and exact dataframe passed to `validate()`. Separately test domain-level checks with a fake successful base result and non-empty violation frames. Test the writer's exact path and JSON round-trip.

Unit-test the registration helper with a temporary directory containing the artifact. Cover zero/multiple candidate files, non-object JSON, missing required keys, and invalid `success` types. Mock the Scarlet client and assert that existing training metrics remain unchanged while `metrics_data["data_validation"]` contains the parsed result.

For pipeline wiring, use source or rendered-definition contract tests when importing the pipeline has side effects. Assert the registration argument, `ProcessingInput` destination, named output source, and step dependency. A successful offline graph test does not prove a live SageMaker execution.

## Runtime boundary

Verify dependency declarations, lock metadata, and the Docker installation path separately. A local Great Expectations import failure caused by a broken Python build (for example, missing `_sqlite3`) is an environment prerequisite, not evidence to remove the integration. Use monkeypatched offline tests for logic and the project/container interpreter for a real Scarlet/Great Expectations smoke check.

Keep live verification separately authorized and STG-first: confirm the postprocessing output contains the JSON artifact, registration reads the mounted artifact, and the model registry readback contains both the old metrics and the nested validation object. Do not claim registry/UI visibility from a mocked client call.
