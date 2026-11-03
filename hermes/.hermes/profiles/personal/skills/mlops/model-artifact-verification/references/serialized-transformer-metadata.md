# Serialized Transformer Metadata: pandas Feature-Name Warnings

Use this reference when a deserialized scikit-learn transformer runs successfully but repeatedly emits:

```text
X has feature names, but OneHotEncoder was fitted without feature names
```

## Diagnosis recipe

1. Inspect the serialized artifact's per-transformer `columns` and `fitted_attrs` fields.
2. Inspect the loader's fitted-state restoration path. It may restore `categories_`, scales, and encodings while dropping `feature_names_in_`.
3. Reproduce with a minimal pandas DataFrame using the exact input column names.
4. Capture warnings and compare the loaded metadata:

```python
with warnings.catch_warnings(record=True) as caught:
    warnings.simplefilter("always")
    output = transformer.transform(sample_dataframe)
assert list(encoder.feature_names_in_) == expected_columns
```

## Root-cause fix

When the artifact contains valid original input columns, restore the metadata during loading:

```python
setattr(
    transformer,
    "feature_names_in_",
    np.asarray(input_columns, dtype=object),
)
```

Use the nested transformer's own columns, not the full DataFrame schema. Restore metadata only: do not change categories, feature order, or encoded values. Preserve fallback behavior for old artifacts without valid string column names.

## Regression assertions

The focused test or probe should assert:

- affected encoders have the expected `feature_names_in_`;
- transformation succeeds;
- output shape is unchanged;
- the exact warning is absent;
- temporary verification files are removed in cleanup.

A successful transform alone is insufficient: metadata warnings can indicate that the train/inference schema contract was not preserved.
