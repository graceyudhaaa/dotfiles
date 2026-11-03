---
name: resumable-data-extraction
description: "Use when chunked data pulls must resume after timeouts."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [redshift, s3, sagemaker, retraining, resume, wlm, chunking, mlops]
    related_skills: [test-driven-development, plan, cloud-data-ingestion-debugging, sagemaker-pipeline-migration]
---

# Resumable Chunked Data Extraction

## When to use

A long extraction step loops a date window in fixed chunks (e.g. 90 x 1-day Redshift queries) and writes one parquet per chunk to S3. Classic failure: a warehouse query-monitoring rule or statement timeout (Redshift: `Query (N) cancelled by WLM abort action of Query Monitoring Rule ...`, error 1078) kills the run partway; chunks `chunk_0000..chunk_NNNN` already sit in S3; re-running restarts from `chunk_0000` and re-fetches days you already paid for. The task is usually (a) retry the aborted query, (b) resume from the first missing chunk, or both.

## Core principles

1. **Chunk identity must be the absolute window index, not an ordinal-of-non-empty counter.**
   Name files `..._chunk_{window_index:04d}.parquet` where `window_index = (current_date - start_date) // chunk_size_days`, derived from the loop date. A counter that increments only on non-empty frames desyncs from windows the moment a window returns zero rows, and makes resume numbering wrong. Advance the loop date every iteration (empty or not); only write a file when non-empty.

2. **Detect the resume point from filenames, never from data timestamps.**
   The resume point is the first missing index under the archive prefix the run writes: list S3 objects, parse `users_data_chunk_(\d{4})\.parquet` from each basename, ignore unrelated keys (`manifest.json`, `completed.json`), and return the lowest absent index in `[0, expected_chunks)`. Do NOT derive coverage from min/max `event_timestamp` in the parquet data: lookback windows (e.g. 7 days of history per active-user window) make row timestamps bleed outside chunk boundaries, so data-derived coverage is approximate at best. Empty/unrelated listing => index 0 (full run); all indices present => "archive already complete", raise and refuse.

3. **Before shifting the loop start, find every artifact that is aggregated at END of run.**
   THE trap: pipelines usually accumulate per-chunk state in memory (a text/id map, row counts, URI lists) and only at the end write derived artifacts: manifest.json whose `chunks` list downstream steps read (often feeding training), a combined text parquet, counts. A naive "start the loop at chunk s" resume silently re-derives these from ONLY the fetched tail, dropping the first s days from training and derived tables. Fix requires retaining prior state from the existing archive parquets: seed URI lists with prior URIs and fold prior text/ids from downloaded prior chunks (read only the needed columns), so final artifacts equal what a full run would have produced. Trace downstream consumers of every aggregate before writing any code.

4. **Relax completion guards to `expected - skipped`, not the full expected count.**
   A guard like `if chunk_num != expected_chunks and rows > 0: raise` fires spuriously on a resume where only the tail is fetched. Compare against `expected_non_empty = expected_chunks - resume_start_index` (== `expected_chunks` on a fresh run). Keep the guard able to catch a run that silently drops one of its own windows.

5. **Same-partition filename collisions across reruns make index math ambiguous.**
   If chunk filenames are not run-unique (fixed `chunk_NNNN` names under a monthly `YYYY/MM` archive partition), a second run in the same month overwrites keys as it progresses. A previous full/partial run in that partition means the listing mixes windows from two different runs and resume math is unsafe. Either make keys run-unique, or keep resume opt-in and require an operator pre-check (file count under the partition < expected) before resuming.

6. **Retry ONLY server-side aborts, with a bounded budget.**
   WLM/statement-timeout cancellations abort server-side leaving no partial client state (especially when each call opens a fresh connection), so they are safe to retry. Classify by message markers ("cancelled by WLM abort action", "statement timeout", "Query cancelled", ...) on the lower-cased exception; let fatal SQL errors (syntax, missing table) surface immediately. Use bounded attempts + exponential backoff, log each attempt, re-raise after the last. Be honest in the ticket: if the query deterministically exceeds the rule timeout, retries just re-hit the cap — the real fixes (lighter query, smaller/larger chunk split, raising the rule/queue timeout) are usually out of repo scope.

7. **Resume must be opt-in and default-off.**
   Gate it behind a CLI flag (e.g. `--resume-from-archive`) so scheduled runs stay byte-for-byte unchanged. Fresh-run behavior (no args / empty listing) must be identical to legacy: same filenames from index 0, same manifest. Reuse one clock value (`now`) for both the run window and the archive prefix so a midnight-crossing run lists the same partition it writes.

8. **Publish a per-chunk progress manifest so interruptions self-describe.**
   After each successfully pulled+uploaded non-empty chunk, rewrite + upload the run's progress manifest (chunk URIs pulled so far + CUMULATIVE row count + the planned window dates — see principle 9) to the same key the final manifest will use — but ONLY in the run-scoped/archive location (e.g. `artifacts/archive/{YYYY/MM}/manifest.json`), NEVER the `recent` manifest key that downstream steps read after success (they must never see a partial manifest). The end-of-run final manifest overwrites the same key, so successful-run output changes only by the extra informational keys. Benefits: a future interruption leaves a self-describing resume point (no re-listing), repeated interruptions chain correctly, and prior row counts are persisted. On rerun, read the progress manifest as the AUTHORITATIVE resume input (validate its `chunks` form an exact contiguous prefix `0..k-1`; gapped/oversized -> reject as stale). An operator can also hand-create this manifest to resume a LEGACY interrupted run (backfill: see reference). `num_of_rows` in the final manifest = manifest prior_rows + fresh rows. CAVEAT: the manifest carries URIs + row counts + dates only — ads/text aggregates still require downloading the prior chunk parquets (principle 3); never expect the manifest to substitute for that data. See the reference for how the listing-fallback variant of this design evolved into manifest-only once planned dates were added.

9. **Record the PLANNED WINDOW in the manifest and REPLAY it on resume (window drift).**
   A fresh run derives `end_date = now` at container start, so a RETRY started hours or days after the failure computes a different end_date -> shifted day boundaries -> the chunk-index-to-date mapping no longer matches the already-pulled files. Index-based resume is only correct when the retry REPLAYS the interrupted run's window. Fix: every progress publish (and the final manifest) carries `planned_start` / `planned_end` (tz-aware ISO datetimes of the loop's `start_date`/`end_date`). On resume, validate them (`planned_end - planned_start == timedelta(days=data_days)`) and ADOPT them as the run's window BEFORE deriving partition/dirs/prefixes — queries, chunk indices, filenames, and the archive partition then all match the original run, and a cross-month retry lands its tail in the ORIGINAL partition next to the prior chunks. A file listing cannot tell you which window files belong to, so once planned dates are recorded, DROP the listing fallback and make the manifest the single source of truth: no manifest or an invalid one (missing dates, wrong span, gapped chunks) => fresh full run with a loud warning. Probe the manifest under the current AND previous calendar month's artifact partition (a prompt retry after a late-month failure). Bonus: pre-feature final manifests that lack the date keys are auto-rejected instead of being misread as resume state.

## Workflow

1. Map the current loop: window math (`start_date = end - data_days`), chunk step, filename source (counter vs date), empty-window behavior, per-chunk upload (immediate vs at end), and local-file deletion after upload.
2. Find all end-of-run aggregates and their consumers: manifest `chunks` list (who reads it — often training/refit steps), combined derived parquets, row counts, guards. List them in the plan.
3. Write a pure `first_missing_chunk_index(keys, expected_chunks) -> int` resolver + a basename/URI key parser; unit-test the edge cases (empty, contiguous prefix, gaps, unrelated keys, complete set).
4. Design the resume as: if the manifest records planned dates, ADOPT them as the run window before deriving partitions/prefixes (principle 9); compute `s`; raise if complete; if `s > 0`, seed prior aggregates from existing archive parquets (download via injected callable, read only required columns) and initialize URI lists from prior URIs; start the loop at window `s`; number files by window index.
5. Relax the completion guard per principle 4; wire the listing + downloader through `main()` behind the opt-in flag.
6. Per task: TDD (failing test first), then lint/type check separate from tests, frequent conventional commits, docstrings on new/modified functions. Plan large changes in `.hermes/plans/` first.

## Pitfalls

- Renaming/renumbering chunk files can break downstream globs or manifest expectations; check consumers before touching naming. A suffix that keeps the `users_data_chunk_*` prefix usually stays glob-safe.
- Empty-window handling is often a pre-existing landmine: a guard that already fails runs containing a zero-row window means the pipeline implicitly assumes every window is non-empty. Carry that assumption forward; do not silently "fix" empty-window tolerance in the same change.
- Interrupted runs in a PREVIOUS calendar month live under the old `YYYY/MM` partition; a single current-month probe will not see them. With planned-window replay (principle 9), probe current + previous month and let the adopted end_date route the resumed tail back to the original partition; for gaps longer than ~one month the operator moves/copies the manifest into a probed partition.
- A progress/backfilled manifest WITHOUT `planned_start`/`planned_end`, or whose span != configured `data_days`, must be REJECTED (it resolves to a full run, loudly) — date-less manifests cannot be resumed safely because the window is unknowable. When backfilling by hand, source `planned_end` from the failed job's start (ProcessingJob `CreationTime` / CloudWatch log-stream start, in the pipeline timezone) and set `planned_start = planned_end - data_days`; minute-level fuzz is acceptable for a one-off backfill since code-written manifests carry exact datetimes.
- Seeding prior text from archive parquets adds S3 GETs + reads; read only the columns needed for the aggregates to keep memory bounded.
- A retry test should assert call counts (failures + success) so the backoff path is actually exercised.
- Interrupted runs leave NO final manifest / derived parquets / `completed.json` on S3 — those are end-of-run artifacts written only after the full loop. Resume input is the per-chunk files plus (once implemented) the incremental progress manifest or an operator backfill; NEVER read or require the FINAL manifest to decide whether/how to resume.
- Backfilled/progress manifests carry `num_of_rows` that an operator supplied by hand: count rows via parquet FOOTER metadata (`pyarrow.parquet.ParquetFile(path).metadata.num_rows`) without loading data, and treat an existing manifest at the same key from an EARLIER same-month run as the same-partition rerun hazard (principle 5) — verify before overwriting.
- SageMaker ProcessingSteps have FIXED `job_arguments` per step definition; to keep scheduled runs default-off yet allow an ad-hoc resume, expose an execution-time pipeline parameter (e.g. `ParameterString(name="resume_from_archive", default_value="false")`) in the step's `job_arguments`, declare it via `Pipeline(..., parameters=[...])`, and start with `pipeline.start(parameters={...})`. Entrypoint flag shape: when the pipeline ALWAYS appends the parameter as a value (`job_arguments=["--flag", param]`), parse a PLAIN value argument (`default="false"` + truthy-set check `str(v).lower() in ("true","1","yes")`) — `store_true`/`nargs="?"` only if bare manual `--flag` invocations must also work.
- When the operator trigger is a GitLab CI manual job (common for these pipelines) rather than a local CLI, hop the opt-in through a CI variable: job variable `RESUME_FROM_ARCHIVE: "false"` (overridable to `"true"` when the job is run manually), a small shell snippet that appends `--resume-from-archive` only when it equals `true`, then the CLI flag feeds the pipeline parameter. Default stays false so routine/scheduled runs are unchanged.
- Deploy ordering bites: the resume code must be DEPLOYED before the resume trigger is pulled. An old image ignores the new manifest argument and silently starts a full re-fetch from chunk 0000 — exactly the cost resume was meant to avoid. Before starting the retry, confirm the running image carries the feature (start-of-run window log line, new job argument present, or CI build/ECR tag timing).
- Test technique when the S3 upload helper deletes local files after upload (upload-then-unlink): end-of-run local manifest files no longer exist once the run returns, so unit tests must snapshot file contents INSIDE a fake uploader at upload time (read `local_path` when the destination key matches) and assert on those snapshots — not on local paths after the run.

## Reusable reference

See `references/gandalf-retraining-user-data.md` for a worked case: gandalf-sagemaker prd user-data retrieval (90 x 1-day chunks), the WLM abort transcript, scarlet-mlops utils API notes, the resume design traps mapped to concrete files, and the progress-manifest/backfill design iteration.
