# Timestamptz columns, parameter binding, and window semantics (DMS feeds, verified 2026-08)

Companion to `duckdb-read-and-window-patterns.md`. Session-verified against a
real DMS ads parquet (83 CDC rows, created_at as native TIMESTAMPTZ).

## Silent-zero-rows: bound STRING param vs native timestamptz column

DMS feeds carry two clocks with different types and timezones:

- `binlog_timestamp` — STRING, UTC (`2026-08-28 00:00:02.000000`).
- business columns such as ad `created_at` — native `TIMESTAMP WITH TIME ZONE`,
  Asia/Jakarta (WIB, +7), e.g. `2026-08-28 14:01:00+07`.

`WHERE created_at >= ?` bound to the string `'2026-08-28 07:00:00'` does NOT
raise — it matches nothing and returns 0 rows. `try_cast(created_at AS
TIMESTAMP)` on the column is a no-op (already a timestamp), so the fix is to
cast the PARAMETER:

```sql
WHERE try_cast(created_at AS TIMESTAMP) >= try_cast(? AS TIMESTAMP)
```

Synthetic parquet written via pandas (plain TIMESTAMP/VARCHAR columns) does
NOT reproduce this; the native timestamptz type only shows up in the real
file. Keep one real-fixture integration test for every windowed read.

## Two window semantics — don't conflate them

- Redshift-merge alignment: enrichment window == the Redshift extract's own
  filter (`created_at >= feature-store MAX(created_at)`). Pass the SAME naive
  string to both sides; Redshift compares naive strings, DuckDB gets the same
  value → like-for-like, no conversion needed. Dedup still orders by
  `binlog_timestamp`; missing DMS rows fall back to the Redshift value via
  `combine_first`. An upper bound slightly wider than Redshift's
  `DATE_TRUNC('hour', GETDATE()+7h)` cutoff (e.g. now-UTC + 2h) guarantees no
  extract-returned ad is missed.
- Change-driven incremental: window on `binlog_timestamp` (CDC arrival),
  because edits to old rows land under the edit date, not `created_at`.

## Fixture window trap

One DMS file can hold keys CREATED over months (created_at spans
2026-05→08) whose CDC events all landed in a single 1-minute binlog window.
An hourly `created_at` window on such a fixture returns 0 rows — correct
behavior, not a bug. Integration tests must use a window spanning the
fixture's own created_at range (or derive min/max from the file); hourly
assertions belong on the binlog clock.
