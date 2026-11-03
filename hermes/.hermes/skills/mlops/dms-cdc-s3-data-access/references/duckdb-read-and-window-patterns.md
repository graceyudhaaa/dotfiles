# DuckDB read patterns for DMS feeds (verified DuckDB 1.5.5, 2026-08 session)

Session-verified details behind the umbrella SKILL.md. All claims below were
tested against a real DMS `ads` parquet (83 CDC rows / 56 unique keys /
2,534-char descriptions intact).

## read_parquet column projection: do NOT rely on it

DuckDB 1.5.5's `read_parquet` has NO `columns=` parameter (that exists in
older versions / pyarrow's API). Attempting `columns=['id','description']`
fails:

- named form: `Binder Error: Invalid named parameter "columns" for function read_parquet`
- positional form: `Binder Error: No function matches ... 'read_parquet(VARCHAR, VARCHAR[])'`

The only projection-ish parameter is `schema` (MAP), which requires exact
logical types and rejected common guesses (`schema=map(['id','description'], ['BIGINT','VARCHAR'])` → `Invalid Input Error: 'schema' expects a STRUCT as the value type of the map`).

Working alternative for multi-file reads with possible schema drift:
`read_parquet(?, union_by_name = true)` — verified.

Practical consequence for S3: don't advertise column pruning via
`read_parquet` options; rely on DuckDB's columnar/predicate pushdown to read
only what the query touches, and keep the SELECT list explicit. In SQL strings
built in code, parameterize only the path (and window bounds); never bind
function options like `columns`/`schema` as `?` parameters.

## Hourly/incremental windows: day-partitioned globs + timestamp filter

DMS S3 layout is day-partitioned: `in/<schema>/<table>/YYYY/MM/DD/<ts>-<seq>.parquet`.
The filename segment after the date is a sequence number, NOT an hour — there
is no hour in the key. To read "one hour":

1. Build one glob per UTC day the window touches (usually 1; 2 when the hour
   crosses midnight):
   ```python
   def day_paths(root: str, start: datetime, end: datetime) -> list[str]:
       paths, day = [], start.date()
       last = (end - timedelta(microseconds=1)).date()
       while day <= last:
           paths.append(f"{root}/{day:%Y/%m/%d}/*.parquet")
           day += timedelta(days=1)
       return paths
   ```
2. Pass the glob list as the `read_parquet` target, then filter:
   `WHERE try_cast(binlog_timestamp AS TIMESTAMP) >= ? AND < ?` with
   naive-UTC datetime params (strip tzinfo before binding).

Sampling ladder for notebooks (fastest first): one exact object →
one day glob → one month glob. Avoid the full `*/*/*/*` tree while iterating.

## Incremental watermark guidance

- The DMS change time is `binlog_timestamp`, NOT the business timestamp
  (e.g. ad `created_at`). CDC files arrive late and carry updates for old
  rows; a watermark on `created_at` / feature-store `MAX(created_at)` misses
  every update to an old row.
- Start with an overlap window (`last_run - 2h` → now); Feature Store
  ingestion is an upsert by key so replay is safe. Move to a persisted
  checkpoint (`last_binlog_timestamp`) once stable; write it only after
  ingestion succeeds.
- Keep Redshift values as fallback via `combine_first`/`fillna` for rows not
  yet flushed by DMS.

## Feature Store limits (do not blame the store first)

SageMaker Feature Store max record 350 KB, max feature value 350 KB, record
identifier 2 KB (docs: feature-store-quotas). A ~2,500-char description is
nowhere near these. When "truncated description in feature store" appears,
measure at each boundary (source parquet → Redshift extract → transform →
offline/online store) and fix the first boundary that cuts — usually the
Redshift replicate column or an over-aggressive text-cleaning regex.

## Merge alignment

The dedup query aliases `id AS ad_id`; when merging back into an extract that
already uses `ad_id`, merge on `ad_id` (not `id`) with
`suffixes=('', '_dms')` and `combine_first` — otherwise the merge silently
produces NaN-filled duplicate columns.

## Notebook execution loop (nbconvert)

Run `jupyter nbconvert --to notebook --execute --inplace` from OUTSIDE the
project dir (`cd /tmp`): `uv run` inside a poetry non-package project
(`package-mode = false`) fails at build with
`RuntimeError: Building a package is not possible in non-package mode`.
Verify executed notebooks by reading them back with `nbformat` and asserting
no `output_type == 'error'` cells. JSON authoring gotcha: `\n` inside
markdown cells must be escaped (`\\n`) and `\'` is an invalid JSON escape —
use double-quoted Python strings inside single-quoted JSON strings.
