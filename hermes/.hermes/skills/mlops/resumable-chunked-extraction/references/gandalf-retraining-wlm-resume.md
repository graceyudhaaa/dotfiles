# Worked example: gandalf user-data retrieval (WLM timeout + resume)

Repo: `/home/grace_yudha/code/gandalf-sagemaker`, branch `DWH-6032/unified-gandalf-retraining`.
Step: `pipelines/retraining/tasks/get_user_data.py` -> `run_user_data_retrieval(...)`; queries built by
`gandalf/retraining_queries.py::build_user_data_query`; run inside a SageMaker ProcessingStep
(`GetUsersDataStep`) via Scarlet `S3Utils` uploads (bucket `gandalf-{env}`, region ap-southeast-1).

## The incident

prd run (90-day window, `data_days=90`, `chunk_count=90`, 1 day/chunk) died mid-loop when a chunk
query was cancelled by the WLM Query Monitoring Rule `adhoc_query_execution_timeout`:

```
error:  Query (635430176) cancelled by WLM abort action of Query Monitoring Rule "adhoc_query_execution_timeout".
code:  1078   location: wlm_query_action.cpp:196
```

`scarlet_mlops.utils.redshift.read_redshift` = psycopg2 + `pd.read_sql_query` (new connection per
call, no partial client state on abort). Classifier markers that worked:
`cancelled by WLM abort action`, `cancelled by the query monitoring`, `statement timeout`,
`Query cancelled`, `WLM QMR` (match on lower-cased message). Retry with exponential backoff,
3 attempts, only for those markers.

## S3 layout (the contracts resume relies on)

- Chunks: `s3://gandalf-{env}/retraining/users_data/{recent,archive/YYYY/MM}/users_data_chunk_NNNN.parquet`
  (NNNN = absolute window index; `YYYY/MM` = month of the run's `end_date`).
- End-of-run artifacts only: `ads_data/{recent,archive/YYYY/MM}/all_ads_text.parquet` and
  `artifacts/{recent,archive/YYYY/MM}/manifest.json` + `completed.json` are written AFTER the full
  loop. A killed run leaves ONLY partial chunk parquets (recent + archive).
- Final manifest JSON keys (retrieval): `chunk_count, chunks, num_of_rows, all_ads_count,
  all_ads_text, keys, embeddings, user_transformer, ad_transformer`; the resume feature adds
  `planned_start`, `planned_end` (ISO-8601 with `+07:00`). Downstream reads manifest `chunks` as
  the full training set -> resume must list prior + fresh URIs.
- Resume reads manifest from `artifacts/archive/{YYYY/MM}/manifest.json`, probing current calendar
  month then previous month; partition chosen from the run's (adopted) `end_date`.

## Chunk/ads semantics that forced design choices

- Each chunk's query selects users ACTIVE in window `[current_date, chunk_end)` but returns rows over
  `[current_date - lookback(7d), chunk_end]` — data timestamps bleed before the window, so resume
  coverage cannot be derived from parquet min/max event_timestamp. Use chunk INDEX (window start =
  `planned_start + k*chunk_size`) as the coordinate, never data timestamps.
- `all_ads_text` (ad text table for embeddings) is aggregated in memory across all chunks, including
  `previous_items` text; it cannot be rebuilt from a manifest (URIs+rows only) — resume must
  download each prior chunk parquet once and re-read its four text columns
  (`parameters_item_id, text_combined, previous_items, previous_texts`).
- Every daily window is assumed non-empty (old end guard fails otherwise); resume relaxes the guard
  to `expected_chunks - resume_start_index` but still fails on empty windows.

## Start-of-run log (user-facing requirement)

After window resolution/adoption, before any query:
`User activity window: data_start=%s, data_end=%s (%s day(s) in %s chunks of %s day(s), tz %s)`
with `start_date.date().isoformat()` / `end_date.date().isoformat()` — for a fresh 90-day run on
2026-09-03: `data_start=2026-06-05, data_end=2026-09-03`. Replaces the older pre-loop "Starting ...
user-data retrieval" log.

## Verified backfill example (2026-09-03 prd)

Interrupted run had pulled 33 chunks (0000..0032). Operator-corrected manifest at
`s3://gandalf-prd/retraining/artifacts/archive/2026/09/manifest.json`:

```json
{
  "chunk_count": 33,
  "chunks": ["s3://gandalf-prd/retraining/users_data/archive/2026/09/users_data_chunk_0000.parquet",
             "... through ..._0032.parquet, ascending"],
  "num_of_rows": 15259340,
  "planned_start": "2026-06-05T00:00:00+07:00",
  "planned_end": "2026-09-03T00:00:00+07:00",
  "all_ads_count": null, "all_ads_text": null, "keys": null,
  "embeddings": null, "user_transformer": null, "ad_transformer": null
}
```

Mistake caught during validation: first draft used `data_start`/`data_end` keys — resume code only
reads `planned_start`/`planned_end`, so it would have been rejected (fresh full run).

## S3 verification commands (run with the operator's own credentials)

```
aws s3 ls s3://gandalf-prd/retraining/users_data/archive/2026/09/ | grep -c 'users_data_chunk_.*\.parquet'
# expect 33, none beyond _0032
aws s3 cp s3://gandalf-prd/retraining/artifacts/archive/2026/09/manifest.json - | python3 -m json.tool | grep -E 'planned_(start|end)'
```

Row counts for a backfill: `aws s3 cp --recursive <prefix> /tmp/bf/ --exclude '*' --include
'users_data_chunk_*.parquet'`, then sum `pyarrow.parquet.ParquetFile(path).metadata.num_rows` (footer
metadata only, no full read). `planned_end` for a legacy backfill ~ the failed ProcessingJob's
`CreationTime` in Asia/Jakarta; date-only values are accepted as midnight WIB.

## Test pattern that proves replay

Run clock 2026-09-03 but manifest planned window 2026-05-22..2026-08-20 with 12 prior chunks:
assert exactly 78 queries, first query embeds 2026-06-03 (planned_start + 12d), files land in
`users_data/archive/2026/08/` (partition of the ADOPTED end_date), final manifest `chunks` length
90 with `num_of_rows == 3456 + 78`, and the log shows `data_start=2026-05-22, data_end=2026-08-20`.

## Production wiring

Flag reaches the container via a `ParameterString(name="resume_from_archive", default_value="false")`
on the ProcessingStep `job_arguments`; argparse in the task accepts `--resume-from-archive` with
`nargs="?", const=True` + bool type so a bare flag and an explicit value both parse. Scheduled runs
keep the default "false". Upsert once, then `pipeline.py start --resume-from-archive`.
