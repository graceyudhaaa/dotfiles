# Concrete Recipe: Frodo DWH-5812 (DMS description enrichment with DuckDB)

Session-verified recipe for reading a DMS CDC parquet feed and enriching a
Redshift extract with full source text. Context: Frodo ads-v1 pipeline,
bucket `s3://doppler-olxid-prd-dms-transactionaldb`, table path
`in/panamera_olxid/ads/YYYY/MM/DD/*.parquet`.

## Verified fixture facts (20260828-000103909.parquet)

- 83 raw CDC rows, 56 unique ad_ids (27 duplicate CDC updates).
- `description` max length 2534 chars (ad_id 932210237, status active).
- `created_at`: TIMESTAMPTZ, Asia/Jakarta (WIB +7), range 2026-05-23 →
  2026-08-28 — ads created over months, all CDC events in one 1-minute binlog
  window (00:00:02–00:01:03 UTC).
- `binlog_timestamp`: STRING, UTC.
- Dedup by binlog → 56 latest non-deleted ads; max description 2534; no nulls.

## Utility API (frodo/utils/dms.py)

- `day_glob_paths(dms_root, window_start, window_end) -> list[str]` — one
  `YYYY/MM/DD/*.parquet` glob per UTC day the window touches (2 globs when the
  window straddles midnight). Window strings parsed via `datetime.fromisoformat`.
- `read_dms_descriptions(paths, window_start, window_end, con=None) -> DataFrame`
  — the dedup SQL above; returns `ad_id` (int) + `ad_description` (str).
  `union_by_name=true`; both window params wrapped in `try_cast(? AS TIMESTAMP)`.
- `merge_dms_descriptions(df, dms_df) -> DataFrame` — left-merge on `ad_id`,
  DMS value wins, Redshift value is fallback; no-op when dms_df empty;
  drops the temp `_dms` column.

## Key test lesson

Unit tests wrote string-typed synthetic parquet and passed while the
real-fixture integration test failed (0 rows): native TIMESTAMPTZ columns
compared against bound strings match nothing, SILENTLY. The fix is
`try_cast(? AS TIMESTAMP)` on the bound params — only the real fixture test
catches this class of bug. Always include a real-file integration test with
`@pytest.mark.skipif(not os.path.exists(FIXTURE), ...)`.

## Ingestion wiring pattern (features/ads/v1/jobs/ingestion.py)

```python
window_start = format_extract_window(
    athena.get_latest_feature_store_timestamp(event_time_feature_name=EVENT_TIME_NAME)
)
window_end = format_extract_window(
    (datetime.now(timezone.utc) + timedelta(hours=2)).replace(microsecond=0)
)
dms_descriptions = read_dms_descriptions(
    paths=day_glob_paths(DMS_S3_ROOT, window_start, window_end),
    window_start=window_start, window_end=window_end,
)
df = merge_dms_descriptions(df, dms_descriptions)
```

- Lower bound = exact feature-store MAX string (identical to Redshift's).
- Upper bound = now-UTC + 2h margin to cover Redshift's
  `DATE_TRUNC('hour', GETDATE() + INTERVAL '7 hours')` cutoff.
- Keep the Redshift extract untouched; enrichment happens after extract,
  before transform. `format_extract_window()` handles both datetime objects
  and ISO-8601 `Z` strings → `"%Y-%m-%d %H:%M:%S"`.

## Notebooks (validation-first workflow)

- `dwh_5812_dms_duckdb_description.ipynb` — full-tree glob version.
- `dwh_5812_hourly_dms_description.ipynb` — hourly window version with
  `USE_LOCAL_FIXTURE` switch; `day_paths()` helper; `union_by_name=true`.
- Execution: `cd /tmp && uv run --with jupyter --with duckdb --with pandas
  --with nbclient python3 -m jupyter nbconvert --to notebook --execute
  --inplace <nb>` — must run OUTSIDE the frodo repo (poetry non-package mode
  breaks `uv run` from inside).
- Verify by reading outputs back with nbformat and asserting no `error` cells;
  a 0-output execute can be a silent failure.

## S3 in SageMaker processing

```sql
INSTALL httpfs; LOAD httpfs;
CREATE SECRET IF NOT EXISTS dms_s3 (TYPE S3, PROVIDER CREDENTIAL_CHAIN);
```

Role needs `s3:GetObject` + `s3:ListBucket` on the DMS bucket; cross-account
buckets additionally need a bucket policy grant. `duckdb` must be a RUNTIME
dependency (pyproject `[project].dependencies`), not dev-only, or the
Processing image won't ship it.
