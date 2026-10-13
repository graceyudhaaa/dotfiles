---
name: cloud-data-ingestion-debugging
description: "Use when typed cloud data ingestion fails at serialization."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [cloud, ingestion, pandas, serialization, schema, debugging, mlops]
    related_skills: [systematic-debugging, test-driven-development, project-reconnaissance]
---

# Cloud Data-Ingestion Debugging

## Purpose

Use this skill when a cloud service rejects a row, field, or record during ingestion even though the source query appears valid. The main risk is an implicit conversion at the boundary: database numerics becoming Python `Decimal` objects, pandas object columns becoming strings, or non-finite values reaching a provider that accepts only a narrower type.

Core principle: validate the final provider payload contract, not merely the upstream SQL type or dataframe display.

## Workflow

1. Read the provider error literally.
   - Record the row index, feature/field name, provider type, and accepted representation.
   - Distinguish schema mismatch, parse failure, range failure, null handling, and transport failures.

2. Trace the complete value path.
   - Source SQL/database type.
   - Driver return type (`Decimal`, string, integer, float, timestamp, etc.).
   - pandas dtype and missing-value representation.
   - Every preparation/casting/cleaning function.
   - The exact SDK call that serializes the row.
   - Existing remote schema, especially when the feature group/table already exists and definitions are not recreated.

3. Build a tight offline reproduction at the last local seam.
   - Use a tiny dataframe containing the failing field and representative valid/invalid values.
   - Include oversized decimals, `NaN`, positive/negative infinity, null, and a valid value when the provider has a numeric range contract.
   - Assert final values and dtypes immediately before the SDK call.
   - Run the focused test first and confirm it fails for the expected reason.

4. Normalize to the provider contract explicitly.
   - Do not rely on pandas dtype inference or provider-side parsing.
   - For IEEE-754 fractional fields, coerce decimal-like objects to `float`, then explicitly handle non-finite or unrepresentable values using the project’s established missing-value policy.
   - Preserve identifier and categorical fields; do not broadly convert every object column to numeric.
   - If invalid values should not be silently replaced, fail with a field/row diagnostic instead; choose based on the existing data-quality contract.

5. Verify in layers.
   - Focused regression test: exact boundary behavior.
   - Valid broader suite: exclude only independently blocked optional tests and report the exclusion.
   - Compile/static checks and diff validation.
   - Cloud/staging ingestion only after explicit authorization/readiness; offline tests do not prove remote ingestion.

## Testing guidance

Prefer a regression test at the preparation seam rather than mocking the provider’s parser. It should prove that the dataframe handed to the SDK contains values the provider can represent. Include a test for database `NUMERIC` values arriving as `Decimal`, because object-typed columns can bypass `is_numeric_dtype` branches and get stringified.

When the project already converts missing numeric values to a sentinel such as `0.0`, preserve that convention consistently and document it. Otherwise, prefer a visible validation error over silent corruption.

## Pitfalls

- A Redshift/PostgreSQL `NUMERIC` declaration does not guarantee that pandas will return a native numeric dtype.
- `astype(str)` can move validation downstream and hide the real source of a typed-ingestion failure.
- `float()` may produce infinity for an oversized decimal; always check finiteness after conversion.
- A successful SDK method invocation is not proof that every row was accepted; wait for and inspect ingestion results.
- Full-suite collection failures from missing optional dependencies are separate from failures in the changed behavior; report them independently.
- Do not run staging or production ingestion merely to validate an offline conversion fix without explicit readiness confirmation.

## Reusable reference

See `references/decimal-to-ieee754.md` for the tested pandas/SageMaker-style Decimal failure pattern and boundary normalization example.
