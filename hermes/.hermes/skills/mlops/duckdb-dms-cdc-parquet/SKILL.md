---
name: duckdb-dms-cdc-parquet
description: "Use when reading DMS/CDC parquet feeds from S3 with DuckDB."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [duckdb, dms, cdc, parquet, s3, athena, redshift, feature-store, data-lake]
    related_skills: [project-reconnaissance, test-driven-development, model-artifact-verification]
---

# DuckDB + DMS CDC Parquet

## When to Use

- Reading AWS DMS transactional-database parquet feeds
  (`s3://<bucket>/in/<schema>/<table>/YYYY/MM/DD/*.parquet`) — CDC changelogs
  where one entity appears multiple times (Op I/U/D rows).
- Enriching Redshift-extracted features with full source text from the DMS feed
  (classic case: a truncated description column in a replicate table).
- Validating a DuckDB query against a local downloaded parquet fixture before
  production wiring.

## Core Facts

- DMS CDC files carry `Op` (I/U/D), `binlog_timestamp` (STRING), `transact_seq`,
  `valid_to`. Layout is day-partitioned ONLY (`YYYY/MM/DD`) — no hour in the key.
- The full source value lives in the parquet; the replicated SQL table may
  truncate it (fixed-width VARCHAR) — read the parquet, not the replicate table,
  for full text.

## Dedup to Latest State per Entity

Verified pattern (filter on the entity timestamp, dedup on binlog):

```sql
WITH ranked AS (
  SELECT id AS ad_id, description AS ad_description, "Op" AS op,
         try_cast(binlog_timestamp AS TIMESTAMP) AS binlog_time, transact_seq,
         row_number() OVER (
           PARTITION BY id
           ORDER BY try_cast(binlog_timestamp AS TIMESTAMP) DESC,
                    transact_seq DESC,
                    CASE WHEN "Op" = 'D' THEN 1 ELSE 0 END DESC
         ) AS rn
  FROM read_parquet(?, union_by_name = true)
  WHERE try_cast(created_at AS TIMESTAMP) >= try_cast(? AS TIMESTAMP)
    AND try_cast(created_at AS TIMESTAMP) < try_cast(? AS TIMESTAMP)
)
SELECT ad_id, ad_description
FROM ranked
WHERE rn = 1 AND op <> 'D'
```

Ordering: `binlog_timestamp` → `transact_seq` → delete-last; then drop
`rn > 1` and `Op = 'D'` (a trailing delete means the entity is gone).

## DuckDB Gotchas (all observed in practice)

- `read_parquet` `columns=` CANNOT be a bound parameter (`?`) — literal only,
  and in 1.5.x it is positional-only, not a named arg. Prefer
  `union_by_name = true` for schema-drift tolerance across daily files.
- Bound window params MUST be cast in SQL (`try_cast(? AS TIMESTAMP)`).
  Comparing a native TIMESTAMPTZ column against a bound string **silently
  returns 0 rows with no error** — the single most dangerous failure mode.
- Parquet timestamptz keeps the writer's timezone (e.g. `Asia/Jakarta` WIB)
  while `binlog_timestamp` may be UTC — two clocks in one file. When the
  Redshift query compares with naive strings, pass the SAME naive string to
  DuckDB (like-for-like, no conversion) so both sides filter identically.
- S3 read inside a SageMaker job:
  `INSTALL httpfs; LOAD httpfs; CREATE SECRET (TYPE S3, PROVIDER CREDENTIAL_CHAIN)`
  — role credentials are picked up automatically. IAM needs
  `s3:GetObject` + `s3:ListBucket`; cross-account buckets need a bucket policy.
- Hour windows: read the day glob(s) `YYYY/MM/DD/*.parquet` (two if the hour
  straddles midnight), then filter timestamps in SQL. Never scan `*/*/*/*`
  while iterating.

## Window Alignment with Redshift Incremental Extracts

- Redshift pattern: `entity_ts >= latest_feature_store_ts AND entity_ts <
  DATE_TRUNC('hour', GETDATE() + INTERVAL '7 hours')`.
- Extract the timestamp formatting into a pure function used by BOTH queries so
  the window string is provably identical (lower bound = feature-store MAX;
  upper bound = now + a small margin such as +2h to cover Redshift's
  truncated-hour cutoff).
- Enrichment merge (DMS wins, Redshift fallback):

```python
if dms_df.empty:
    return df
merged = df.merge(
    dms_df.rename(columns={"ad_description": "ad_description_dms"}),
    on="ad_id", how="left",
)
merged["ad_description"] = merged["ad_description_dms"].combine_first(merged["ad_description"])
return merged.drop(columns=["ad_description_dms"])
```

## Testing

- Synthetic fixtures: `pd.DataFrame(records).to_parquet(path, engine="pyarrow")`
  with explicit dtype coercion (`df["id"] = df["id"].astype("int64")`).
  Do NOT use `read_json_auto` (uncontrolled dtype inference) or
  `COPY (VALUES ?)` (not bindable).
- ALWAYS add a real-fixture integration test (skipif when fixture missing) with
  notebook-verified numbers as assertions — it catches type/timezone bugs that
  string-typed synthetic fixtures cannot.
- Notebook-first: validate the SQL in an executed notebook against the real
  file before writing production code; notebook outputs become test assertions.

## Notebook Authoring + Headless Execution

- Hand-writing .ipynb JSON: never emit `\'` inside double-quoted JSON strings
  (invalid escape → `NotJSONError`); use `\"` or single quotes in code cells.
- Execute headless: `jupyter nbconvert --to notebook --execute --inplace nb.ipynb`.
- Poetry non-package repos (`package-mode = false`): `uv run` from INSIDE the
  repo fails ("Building a package is not possible in non-package mode") — run
  `uv run --with ...` from OUTSIDE the repo, or use the repo's existing
  `.venv/bin/python` for tests.
- After executing, read cell outputs back with nbformat — a successful nbconvert
  exit with zero outputs can mean silent cell failure; check for `error` cells.

## Pitfalls

- Silent 0-row results on type mismatch — always sanity-check row counts
  against the real file.
- Trusting unit tests with string columns to represent production parquet types.
- Treating the whole-tree glob as cheap — it is not; use exact object / day globs.
- Assuming `columns=` works like a parameter — it fails at runtime, not parse.

See `references/dms-cdc-duckdb-recipe.md` for the concrete Frodo recipe
(utility API, verified fixture numbers, notebook paths, ingestion wiring).
