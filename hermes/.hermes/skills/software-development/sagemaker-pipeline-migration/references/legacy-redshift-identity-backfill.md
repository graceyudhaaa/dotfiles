# Legacy Redshift Identity Backfill

Use this workflow when an existing append-only target lacks the natural-key columns required by a new idempotent loader.

## Safety contract

- Default to dry-run SQL generation; require an explicit `--execute` for database mutation.
- Resolve the target from the selected environment configuration rather than accepting arbitrary production identifiers by default.
- Test staging first, then run production as a separate explicit invocation.
- Add the natural-key columns before the new merge loader runs.
- Never assume adding nullable columns makes old rows idempotent: legacy rows still need identity backfilled.
- Preserve the existing surrogate UUID; do not delete rows or regenerate IDs during backfill.

## Matching strategy

For review data, use the source tables' stable identity and match legacy target rows by exact `content` plus `operation_timestamp`. Backfill only when the match is unambiguous (exactly one target row for one `(source, review_id)` candidate). Leave ambiguous and unmatched rows nullable and report them for manual reconciliation. Do not use fuzzy content matching automatically because identical review text can belong to different reviews.

After backfill, query for duplicate `(source, review_id)` keys and unresolved null identities. Reconcile duplicates before enabling the idempotent `MERGE` loader.

## Environment-aware CLI pattern

Expose an environment selector such as `--env stg|prd`, load the repository TOML configuration after setting the environment, and derive database/schema/table from that section. Keep `--execute` opt-in:

```text
python -m <package>.backfill_redshift_review_identity --env stg
python -m <package>.backfill_redshift_review_identity --env stg --execute
python -m <package>.backfill_redshift_review_identity --env prd --execute
```

The first command must not open a database connection. Verify generated SQL for both environments and test the target-resolution function offline.

## Transaction and verification

Run column addition, unambiguous updates, and duplicate reporting in one transaction; roll back on failure. Use identifier validation/quoting for schema and table names. Add offline tests for SQL target qualification, source-table coverage, ambiguity predicates, and environment mapping. Document that local tests do not prove Redshift SQL compatibility or live permissions.

## Redshift dialect verification

Do not assume PostgreSQL syntax is accepted by Redshift. In particular:

- Avoid `ALTER TABLE ... ADD COLUMN IF NOT EXISTS`; query `information_schema.columns` and issue plain `ADD COLUMN` statements only for columns that are absent.
- For `UPDATE ... FROM`, avoid PostgreSQL-style target aliases (`UPDATE table AS target` and, in affected Redshift paths, `UPDATE table target`). Update the qualified table directly and qualify the target column with the physical table name.
- Give the matched target identifier a distinct name such as `target_id`, rather than a generic `id`, to avoid source/target ambiguity.
- Add SQL-string regression assertions for these exact forms, but treat an actual staging execution as the final dialect validation.
- When Redshift reports a syntax error, preserve the complete error context and inspect the generated SQL around the reported line before attempting another fix.
