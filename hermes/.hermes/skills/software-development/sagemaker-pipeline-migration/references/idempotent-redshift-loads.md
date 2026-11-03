# Idempotent Redshift Loads

Use this contract when a SageMaker Processing task may be retried or scheduled more than once per day.

## Natural key and UUID contract

- Keep a stable upstream identity through extraction, classification, and loading.
- For review data, use `(source, review_id)`; review IDs may overlap between Android and iOS.
- Keep `id` as a surrogate UUID. Generate it for a new natural key, but preserve the target UUID on a matched merge.
- Never deduplicate on generated UUID, load timestamp, or mutable review text.
- Reject null/blank natural-key fields before the database boundary.

## Batch normalization

1. Select the required natural-key and mutable columns.
2. If duplicate natural keys occur within the input, choose a deterministic winner. Prefer the greatest source `operation_timestamp`; use stable row order as the tie-breaker.
3. Generate one candidate UUID per normalized input row. The merge ignores that candidate for matched rows.
4. Test missing keys, same review ID across sources, duplicate input keys, and changed classification values.

## Redshift boundary

Use one transaction:

1. Create a transaction-scoped temporary staging table with the target-compatible schema.
2. Load the normalized batch using parameterized values and identifier-safe SQL composition.
3. `MERGE` on both natural-key columns.
4. Update mutable fields for matches.
5. Insert the staging UUID and all required fields for non-matches.
6. Commit; rollback and close the connection on failure.

Do not use a generic DataFrame append helper as the idempotency mechanism. A unique/informational Redshift constraint alone is not enough. Confirm the target table has the natural-key columns and remove or reconcile historical duplicates before the first merge, otherwise one target key may match multiple rows.

## Offline verification matrix

- Run the same classified input twice: one destination row and one stable UUID.
- Change sentiment/categories for an existing key: update in place, no second row.
- Use identical review IDs from separate sources: two rows.
- Put duplicate keys in one batch: deterministic winner only.
- Omit or blank a natural-key column: fail before writer/database calls.
- Assert the SQL matches `source` and `review_id`, not `id` or `operation_timestamp`.

Local fakes prove task normalization and call contracts only. They do not prove target schema readiness, Redshift SQL compatibility, or overlapping-run behavior; those require an explicitly authorized environment verification.
