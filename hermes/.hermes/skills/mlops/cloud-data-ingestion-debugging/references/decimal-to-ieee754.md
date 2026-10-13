# Decimal-to-IEEE-754 Boundary Reference

## Observed failure pattern

A SageMaker Feature Store `Fractional` feature rejected row 0 for `item_mileage` with a validation message requiring a value within the IEEE-754 double range. The source query cast the field to Redshift `NUMERIC(38,3)`. The pandas preparation path only treated native numeric dtypes as numeric; database `Decimal` objects could remain object-typed and be stringified for provider-side parsing.

## Minimal regression fixture

```python
from decimal import Decimal
import pandas as pd

frame = pd.DataFrame({
    "item_mileage": [
        Decimal("1E+400"),  # overflows float conversion
        Decimal("12.5"),
        float("inf"),
        None,
    ]
})
```

## Boundary normalization

```python
values = pd.to_numeric(series, errors="coerce").astype(float)
values = values.where(np.isfinite(values), 0.0).fillna(0.0)
```

The expected result is `[0.0, 12.5, 0.0, 0.0]` with a float dtype. Use the project’s established missing-value policy; if replacing invalid values with zero is not semantically safe, raise a diagnostic error containing the row and field instead.

## Verification distinction

An offline test proves the dataframe handed to the SDK is finite and representable. It does not prove remote feature-group schema compatibility or successful cloud ingestion; those require an explicitly authorized staging/production run and readback of ingestion results.
