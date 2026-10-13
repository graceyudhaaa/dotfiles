---
name: resumable-chunked-extraction
description: "Use when chunked extraction runs need mid-run resume."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [mlops, sagemaker, redshift, s3, resume, checkpointing, wlm]
    related_skills: [sagemaker-pipeline-migration, training-pipeline-porting]
---

# Resumable chunked extraction (DB -> parquet -> S3)

## Purpose

Design or repair extraction loops that pull a large window of data out of a warehouse (typically
Redshift) in fixed-size chunks (e.g. 90 days in 1-day chunks), write each chunk to parquet on S3,
and must survive a mid-run failure (query timeout, WLM abort, instance kill) WITHOUT re-doing the
chunks that already completed when the step is retried. Also covers one-off manual backfills of a
legacy interrupted run.

## Trigger conditions

Use when a task involves:

- a per-chunk query loop that died part-way and left partial S3 artifacts;
- adding "continue/resume" to a chunked extraction step;
- Redshift WLM / query-monitoring-rule timeouts cancelling long chunk queries;
- designing a progress/checkpoint file for a chunked run;
- backfilling resume metadata by hand for a run that predates checkpointing.

## Core design rules

1. **Name chunk files by absolute window index, never by a non-empty ordinal counter.** Derive the
   index from the date: `window_index = (current_date - start_date) // chunk_size`. An ordinal that
   increments only on non-empty frames desyncs from the real window the moment any window is empty,
   and a resume must keep numbering contiguous with what is already on S3.
2. **Write a progress manifest after EVERY chunk, not only at the end.** Record: chunk URIs pulled
   so far (contiguous prefix), cumulative `num_of_rows`, and the run's planned window
   (`planned_start`/`planned_end`, tz-aware ISO-8601). One fixed key per partition, overwritten each
   chunk; the final manifest overwrites it again at success. End-of-run-only manifests are useless
   as resume state (a killed run never writes them).
3. **Window-drift trap (the subtle one): a retry must REPLAY the recorded planned window, never
   recompute it from retry-`now`.** A fresh run sets `end_date = now`; a retry hours/days later gets
   a different `end_date`, so every day boundary and the chunk-index-to-date mapping shifts and the
   already-pulled chunks no longer align with indices of the new window. Resume = adopt
   `planned_start`/`planned_end` from the manifest, then start the loop at the first missing index.
4. **Derive the archive partition from the (possibly adopted) `end_date`.** Then a cross-month retry
   appends new chunks into the same `YYYY/MM` folder as the prior chunks instead of splitting the
   window across partitions.
5. **End-artifact completeness trap:** final aggregates (ads-text tables, manifests, cumulative row
   counts) are usually built at run end from in-memory state. A naive "skip completed chunks" resume
   silently drops the earlier chunks from downstream consumers. Seed the aggregate from archived
   prior chunks before the loop (re-read only the columns you need), and seed the chunk-URI list with
   prior URIs so the final manifest lists the FULL set.
6. **Relax the end guard by the skipped prefix, not the whole window.** If the old code fails when
   non-empty chunk count != expected total, a resume that legitimately fetches only the tail would
   trip it. Compare against `expected - resume_start_index`. Keep failing on genuinely empty windows
   unless the pipeline explicitly tolerates them.
7. **Retry server-side query aborts with bounded backoff; classify by message substring** (e.g.
   "cancelled by WLM abort action", "statement timeout"). Never retry fatal SQL errors. Honest
   caveat: if the query deterministically exceeds the cap, retry just re-hits it — checkpointing
   still guarantees each attempt leaves a resume point; real fixes (lighter query, WLM rule/queue)
   are separate follow-ups.
8. **Log the window in operator terms at run start** (after resolution/adoption):
   `User activity window: data_start=YYYY-MM-DD, data_end=YYYY-MM-DD (N days in M chunks ...)` where
   `data_end` is the run date and `data_start = data_end - data_days` for fresh runs. One
   authoritative pre-query log line beats scattered "starting retrieval" lines.

## Pitfalls

- Keys must be exactly `planned_start`/`planned_end`; operator backfills using `data_start`/
  `data_end` are silently invalid (validator should name the missing keys in its warning).
- Accept `YYYY-MM-DD` date-only values (interpret as midnight in the pipeline timezone) to keep
  backfills easy, but prefer full offset datetimes for exact replay.
- Validate `planned_end - planned_start == data_days` so a config change between runs cannot resume
  silently against the wrong window.
- Progress manifest is last-writer-wins on one key per partition: correct for sequential retries
  (you always retry the latest attempt), ambiguous if two overlapping windows run in the same month.
- Crash between chunk upload and manifest update leaves the manifest lagging by one chunk — resume
  re-fetches that one window idempotently; safe by design, document it.
- Row counts for backfills come from parquet footer metadata (`pyarrow.ParquetFile(...).metadata.num_rows`),
  not from S3 listings.

## Backfill contract (legacy interrupted runs)

Validate any hand-built resume manifest against: contiguous chunk-URI prefix `0..k-1` (gaps or
oversized indices -> reject), parseable planned dates with span == `data_days`, integer
`num_of_rows`. Place it at the partition key the code probes (usually current calendar month, then
previous). Chunk URIs inside are absolute, so manifest location need not match chunk file month.

## Validation approach

TDD the pure pieces: window-index naming under resume, prefix validation, date parsing/adoption,
progress-manifest content progression per chunk, relaxed guard math, and the log line. Use a run
clock deliberately LATER than the manifest's planned window to prove replay (assert the first query
embeds `planned_start + k*chunk`, not the retry date, and files land in the partition of the adopted
`end_date`).

## References

- `references/gandalf-retraining-wlm-resume.md` — worked example: gandalf user-data retrieval step
  (90-day prd window), WLM `adhoc_query_execution_timeout` classifier, chunk/manifest schema, S3
  verification commands, and the corrected backfill manifest.
