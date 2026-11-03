---
name: dms-cdc-s3-data-access
description: "Use when reading DMS CDC parquet on S3: dedup and enrich."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [dms, cdc, s3, parquet, duckdb, athena, redshift, feature-store, data-lake]
    related_skills: [project-reconnaissance, model-artifact-verification, systematic-debugging]
---

# DMS CDC S3 Data Access

## Purpose

Read and query AWS DMS (Database Migration Service) CDC parquet feeds on S3: understand the file layout and CDC change-record semantics, deduplicate to the latest row per primary key, and enrich other systems (Redshift replicate tables, feature stores, model inputs) with the full-fidelity source values those feeds contain.

## When to Use

- A pipeline needs data from a DMS-replicated bucket such as `s3://<env>-dms-transactionaldb/in/<schema>/<table>/YYYY/MM/DD/*.parquet`.
- A feature store / model input has truncated or flattened text and the full value exists in the source parquet (common when Redshift `livesync.*` replicate tables hold VARCHAR(2000) copies of longer source columns).
- Someone asks "read X from the S3 data instead of Redshift" for a DMS-fed table.

## DMS Layout and CDC Semantics

- Object layout: `s3://<bucket>/in/<schema>/<table>/YYYY/MM/DD/<timestamp>-<seq>.parquet` (year/month/day partitions).
- Each file contains CHANGE RECORDS, not a clean snapshot: one primary key appears multiple times across files and even within one file (status updates, re-flushes). `count(*)` != `count(DISTINCT id)` is normal.
- Columns: all source table columns, plus DMS envelope columns:
  - `Op` — `I` (insert), `U` (update), `D` (delete). Present in CDC mode; full-load files may have all-`I` or no `Op`.
  - `binlog_timestamp` — STRING (fixed-width, e.g. `2026-08-28 00:00:02.000000`); the ordering key for "latest state".
  - `valid_to` — row validity window (bitemporal source), NOT a reliable dedup key.
  - `transact_seq` — tie-breaker for same-`binlog_timestamp` events.
- "Latest state" = the row with max `binlog_timestamp` per key, preferring non-`D` rows; a `D` after the last `I/U` means the record was deleted (drop it).

## Verified DuckDB pattern (read directly in-process, no catalog)

DuckDB reads S3 parquet natively via the `httpfs` extension and picks up IAM role creds automatically (`CREATE SECRET ... PROVIDER CREDENTIAL_CHAIN`). Ideal for SageMaker Processing jobs / notebooks — no Athena cost, no Glue dependency. Verified against a real DMS file: 83 rows / 56 unique keys collapsed to 56 latest rows, max description length 2534 chars preserved intact.

```python
import duckdb
con = duckdb.connect()
if path.startswith('s3://'):
    con.execute('INSTALL httpfs'); con.execute('LOAD httpfs')
    con.execute("CREATE SECRET IF NOT EXISTS dms_s3 (TYPE S3, PROVIDER CREDENTIAL_CHAIN)")
LATEST_SQL = '''
WITH ranked AS (
    SELECT id, description, title, status, "Op" AS op, binlog_timestamp, transact_seq,
           row_number() OVER (
               PARTITION BY id
               ORDER BY try_cast(binlog_timestamp AS TIMESTAMP) DESC,
                        transact_seq DESC,
                        CASE WHEN "Op" = 'D' THEN 1 ELSE 0 END DESC
           ) AS rn
    FROM read_parquet(?)          -- single file, explicit URI list, or 's3://.../ads/*/*/*/*.parquet' glob
)
SELECT id AS ad_id, description AS ad_description, title AS ad_title, status AS ad_status
FROM ranked WHERE rn = 1 AND op <> 'D'
'''
latest = con.execute(LATEST_SQL, [path]).fetchdf()
```

Ordering matters: `binlog_timestamp` first, `transact_seq` second, delete-last tie-break third. The `op <> 'D'` filter then removes deleted keys. `try_cast` is safe because the timestamp is a fixed-width string.

## Enrichment pattern (Redshift extract + DMS parquet join)

When the Redshift replicate table truncates a column but the parquet has the full value:

1. Keep the existing Redshift extract unchanged (it owns joins to dims, category filters, status filters).
2. Read the DMS parquet for the relevant window and reduce to latest per key (SQL above), keeping only `{pk, full_value}`.
3. `df = df.merge(dms[['id','full_value']], on='id', how='left')` and fillna with the Redshift value — fallback for brand-new rows DMS has not flushed yet.
4. Bound the parquet read by partition date (the file's YYYY/MM/DD), NOT by business `created_at`: CDC files arrive late and carry updates for old rows.

## Decision matrix: how to read the feed

- **DuckDB in-process (preferred for jobs/notebooks)** — no catalog, no extra AWS product, declarative dedup, role creds auto-picked-up. Add `duckdb` to project deps (pure wheel).
- **Athena** — only if a Glue crawler already catalogs the bucket. CHECK FIRST: `SHOW TABLES` in the Athena workgroup, or inspect terraform for crawler definitions. Existing crawlers often point at a different legacy reservoir bucket, not the DMS bucket. Don't build catalog infra to solve a Python problem.
- **pyarrow-only** — works (it is usually already a dependency), but dedup becomes imperative pandas; DuckDB is less code for the same job.

## Pitfalls

- **Redshift truncation**: DMS replicate tables in Redshift (`livesync.*`) hold fixed-width VARCHAR copies — long text columns (e.g. ad `description`) are silently cut at ~2000 chars. The full text exists ONLY in the source parquet. Symptom: "truncated description in feature store".
- **Do not dedup by `valid_to` or `transact_seq` alone**; use `binlog_timestamp` as the primary ordering key.
- **Regex-flattening text** (e.g. stripping everything outside `[a-zA-Z0-9\s.,\-_]`) destroys newlines/unicode after you went through the trouble of reading full text — relax or drop it for the enriched column.
- **Feast/Postgres secondary paths**: the same truncation often exists in cron-fed tables (`panamera_ads_active` etc.) that also read Redshift; fix the shared extractor or both paths, not just the SageMaker job.
- **IAM**: the reading role needs `s3:GetObject` + `s3:ListBucket` on the DMS bucket; cross-account buckets also need a bucket-policy grant for the role.
- **`binlog_timestamp` is a string** — cast with `try_cast(... AS TIMESTAMP)` rather than relying on lexicographic order.

## Notebook dev loop (validated this session)

For "build a notebook to test the query": write the .ipynb (nbformat 4 JSON), then execute it end-to-end before handing over, using a local parquet download as fixture:

```bash
cd /tmp && uv run --with jupyter --with duckdb --with pandas --with nbclient \
  python3 -m jupyter nbconvert --to notebook --execute --inplace <notebook>.ipynb
```

Run from OUTSIDE the repo: `uv run` inside a poetry non-package project (`package-mode = false`) tries to build the project and fails with `RuntimeError: Building a package is not possible in non-package mode`. Verify recorded outputs programmatically with `nbformat` (count cells, assert no `output_type == 'error'`, print stream text).

## Completion Checklist

- [ ] Layout and CDC semantics confirmed against an actual file (rows vs distinct keys, Op values, max column lengths).
- [ ] Dedup SQL verified on a local fixture before any AWS run.
- [ ] Read path bounded by partition date, not business timestamp.
- [ ] Enrichment keeps the original extractor's fallback for not-yet-flushed rows.
- [ ] IAM permissions on the DMS bucket confirmed (incl. cross-account grants).
