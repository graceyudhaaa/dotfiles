# gandalf-sagemaker retraining user-data retrieval (worked case)

Status: analysis authored 2026-09-03 from a plan-mode session; THREE design iterations.
Iteration 1: listing-based resume (below). Iteration 2 (user-requested mid-plan): an
incremental per-chunk progress manifest + operator manual backfill for the CURRENT
failed prd run. Iteration 3 (user-requested, final): planned-window dates in the
manifest + window replay on resume (see last section; supersedes parts of iterations
1-2). IMPLEMENTED the same day (TDD, per-task conventional commits, 70 retraining
tests green, ruff + ty clean) but NOT yet deployed to prd; a production-verified
resume has not happened. Repo facts below were verified by reading the code;
implementation details and the S3 backfill verification are recorded in the
"Implementation record" section at the end. Plan file:
`.hermes/plans/2026-09-03_130055-resume-user-data-wlm-timeout.md`
(repo root `/home/grace_yudha/code/gandalf-sagemaker`, branch
DWH-6032/unified-gandalf-retraining).

## Incident

prd retraining pipeline failed with:

```
error:  Query (635430176) cancelled by WLM abort action of Query Monitoring Rule "adhoc_query_execution_timeout".
code:      1078
location:  wlm_query_action.cpp:196
```

Heavy per-day chunk queries were cancelled by the cluster's adhoc-queue query
monitoring rule after running partway; earlier daily chunks were already
uploaded to S3 (recent + archive).

## Pipeline shape (verified)

- Step: `pipelines/retraining/tasks/get_user_data.py` -> `run_user_data_retrieval(...)`.
  Runs inside SageMaker Processing (`GetUsersDataStep`, `ml.c5.2xlarge`), VPC
  subnets so it can reach Redshift.
- Query builder: `gandalf/retraining_queries.py::build_user_data_query(current_date,
  chunk_end, lookback_days, max_users, max_rows)`. Active-user window is
  `[current_date, chunk_end)`; returned rows include user event history back
  `lookback_days` (7) BEFORE the window -> chunk parquet timestamps bleed ~7 days
  outside the window (why data-derived coverage is unreliable for resume).
- Settings (`config/settings.toml`): `[prd.retraining] data_days=90, chunk_count=90`
  (NO max_users/max_rows caps on prd); `[stg.retraining] data_days=1, chunk_count=1,
  max_users=100, max_rows=10000`; `[default.retraining] chunk_size_days=1, lookback_days=7`.
  End date = now (Asia/Jakarta); `start = end - data_days`.
- Per chunk (non-empty only): writes `users_data_chunk_{chunk_num:04d}.parquet` to
  LOCAL `users_data/recent/` + `users_data/archive/{YYYY/MM}/` (run month), uploads
  both via Scarlet S3Utils (`.../retraining/users_data/recent/...` and
  `.../retraining/users_data/archive/{YYYY/MM}/...`), deletes local after upload.
  `chunk_num` is an ordinal-of-non-empty counter (desyncs if any window is empty).
- END of run only: accumulates `all_ads_text` dict (parameters_item_id -> text_combined,
  plus previous_items/previous_texts split on `,` / `|||`) -> writes
  `ads_data/{recent,archive}/all_ads_text.parquet` and `artifact/{recent,archive}/manifest.json`
  (`chunks` = archive chunk URIs, `num_of_rows`, `all_ads_count`), then `completed.json`.
- Guard: `if chunk_num != expected_chunks and num_of_rows > 0: raise RuntimeError`
  (fails any run containing a zero-row window; prd assumes 90/90 non-empty).
- Downstream: `gandalf/retraining_transformers.py` reads the manifest `chunks` list
  (pd.read_parquet over all user chunks) and `generate_ads_embedding.py` reads
  `all_ads_text` + `all_ads_count` from the manifest -> both prove the resume MUST
  keep `chunks` and ads-text complete across prior + tail, or training silently
  loses the first s days.
- `pipelines/retraining/pipeline.py` declares the six ProcessingOutput dirs so
  SageMaker mirrors them to `s3://gandalf-{env}/retraining/...`; real uploads also
  happen via S3Utils (kept for explicit bucket/key control, user preference).

## scarlet-mlops utils API (v0.9.2, source at ~/code/scarlet-mlops)

- `redshift.read_redshift(query, dbname="panameraods_indonesia")` -> DataFrame.
  psycopg2 + pd.read_sql_query, NEW connection per call -> WLM-cancelled query
  retry is safe (no partial client state).
- `s3.S3Utils(region=...)` methods used here:
  - `upload_file(local_path, bucket, destination_key)` -> s3 URI
  - `download_file(s3_uri, local_file_path, create_dirs=True)` -> Path
  - `list_objects(bucket, prefix="", max_keys=1000)` -> list of dicts w/ `Key`
    (single page; 90 chunk files fit, pagination needed past 1000)
  - also: upload_directory, delete_object, copy_object, read_json_from_s3,
    write_json_to_s3, load_s3_to_df (boto3 get_object -> BytesIO).
- WLM aborts surface as generic psycopg2/DBAPI exceptions whose message contains
  "cancelled by WLM abort action"; no structured error class to catch.

## Resume design decisions (from the plan)

- Resume point = lowest missing archive chunk index under the CURRENT month's
  `users_data/archive/{YYYY/MM}` partition (contiguous 1-day windows -> index ==
  window offset; do not parse dates out of data).
- Filename numbering switches from non-empty ordinal to absolute window index so a
  resumed tail writes `chunk_s..chunk_89`, never restarting at 0000.
- Seeding: before the loop, download prior chunk parquets (indices < s) and fold
  `parameters_item_id/text_combined/previous_items/previous_texts` into
  `all_ads_text` (4-column reads); initialize manifest URI lists with prior URIs so
  the final `chunks` list = 90. `num_of_rows` semantics: iteration 1 counted only
  re-fetched tail windows (prior counts not persisted); iteration 2 (below) carries
  prior rows via the progress manifest so the final total = prior + fresh.
- Guard relaxed to `expected_non_empty = expected_chunks - resume_start_index`.
- Opt-in `--resume-from-archive` flag in `main()`; default path byte-identical.
- Known hazards documented in plan: same-month reruns collide chunk filenames
  (operator pre-check `aws s3 ls ... | grep -c users_data_chunk_.*\.parquet` < 90
  required before resuming); cross-month interruptions not picked up; deterministic
  WLM timeouts need query/queue fixes, not just retry.
- Open questions for the user: backfill runs with reference date != now; whether
  prd should get max_users/max_rows caps to lighten chunk queries.

## Iteration 2 (same session, user-requested): progress manifest + manual backfill

User corrections that reshaped the design:
- "The manifest.json is not there yet, because it only gets uploaded once we finish
  retrieving all chunks." -> an interrupted run leaves NO final manifest / ads parquet
  / completed.json; resume must be driven by per-chunk parquets and/or the progress
  manifest, never by the final manifest.
- "Every time we manage to pull, upload and update the manifest.json on chunks and
  num rows we already pulled. I'll backfill them manually so you can use them for
  this retry run." -> the CURRENT prd failure predates any progress manifest, so the
  operator hand-creates one and the retry run consumes it.

Design deltas vs iteration 1:
- In-loop publish (get_user_data.py `run_user_data_retrieval`, non-empty branch, AFTER
  the two chunk-file uploads + URI appends): build the manifest dict via a shared pure
  `_manifest_payload(chunks, all_ads_text_uri, num_of_rows, all_ads_count)` (also used by
  the end-of-run `_write_manifest` refactor; hoist `ads_filename="all_ads_text.parquet"`
  to a module constant), write it to the LOCAL `artifact_archive_dir/manifest.json`, and
  `s3_utils.upload_file` to `artifacts/archive/{YYYY/MM}/manifest.json`. NEVER publish to
  `artifacts/recent/manifest.json` mid-run (downstream steps read recent only after
  success). Chunk files first, manifest second -> crash tolerance: manifest may lag one
  chunk; next resume's listing fallback re-fetches it idempotently.
- `num_of_rows` starts at `existing.prior_rows or 0` and grows with `len(frame)` -> both
  the progress manifest and the final manifest report cumulative full-window totals on
  fresh AND resumed runs.
- Resume resolution helper `_resolve_existing_chunks(progress_manifest, archive_keys,
  expected_chunks) -> _ExistingChunks(prior_uris, prior_rows, resume_start_index)`:
  (a) manifest source: `chunks` must be non-empty strings forming an EXACT contiguous
  prefix 0..k-1 (len==k and max==k-1); gapped/oversized -> reject as stale, fall back;
  prior_rows from manifest `num_of_rows`; (b) listing fallback: `_first_missing_chunk_index`
  (lowest-gap semantics), prior_rows=None (listing cannot know rows); (c) nothing -> fresh.
  k or s == expected_chunks -> "already complete", raise before any query.
- Backfill spec (Task 8 of the plan; the operator's action for the legacy prd run):
  1. `aws s3 ls s3://gandalf-prd/retraining/users_data/archive/<YYYY/MM>/ | grep 'users_data_chunk_.*\.parquet'`
     -> must be exactly 0000..00K with NO gaps (K+1 < 90, else the run completed).
  2. Count rows WITHOUT loading data: download chunk files, then sum parquet FOOTER
     metadata: `pyarrow.parquet.ParquetFile(path).metadata.num_rows` (pyarrow is a
     project dep). Never sum `aws s3 ls` output; it has no row counts.
  3. Upload to the artifacts partition of the RETRY month (the key the code reads),
     `s3://gandalf-prd/retraining/artifacts/archive/<retry-YYYY/MM>/manifest.json`, with
     `{"chunk_count": K+1, "chunks": [<archive chunk URIs ascending 0000..00K>],
     "num_of_rows": N, ...other keys null}`. Only `chunks` + `num_of_rows` are consumed.
     Chunk URIs are absolute and may point at a DIFFERENT (old) month than the manifest
     location. If a manifest already exists at the target key from an earlier same-month
     run, do NOT overwrite blindly (principle 5 hazard).
  4. Retry run: `ENV=prd python pipelines/retraining/pipeline.py start --resume-from-archive`
     after one `upsert` of the new definition; scheduled/quarterly runs default "false".
- Ads text is NOT in the manifest (URIs + rows only) -> prior-parquet 4-column seeding
  (iteration 1) is still required on resume; re-deriving it is why the manifest can stay
  small. An off-by-something backfilled num_of_rows only skews informational manifest
  metadata, never training/ads artifacts (those come from parquet data).
- Production wiring (Task 7 of the plan; closes "how does the flag reach the container"):
  GetUsersDataStep currently passes NO job_arguments. Add
  `resume_from_archive = ParameterString(name="resume_from_archive", default_value="false")`
  in `build_pipeline()`, set `job_arguments=["--resume-from-archive", resume_from_archive]`
  on the ProcessingStep, and pass `parameters=[resume_from_archive]` to the `Pipeline(...)`
  constructor so `start(parameters={...})` can override. Container argparse: optional-value
  flag `nargs="?"`, `const=True`, type=lambda v: str(v).lower() in ("true","1","yes").
  `pipeline.py start` gains `--resume-from-archive` (store_true) -> parameters mapping;
  `put_triggers` schedule untouched.
- Tests added to the plan for this iteration: resume-from-manifest (78 tail queries, prior
  rows 3456 carried into final num_of_rows, chunks len 90); listing fallback without
  manifest; gapped-manifest rejection (falls back, no bogus complete-error); progress
  manifest published after each chunk with strictly progressive contents (capture
  FakeS3Utils that reads file content at upload time) while artifacts/recent/manifest.json
  uploads exactly once; fresh-run parity; complete-archive raise; relaxed guard with one
  empty tail window (chunk_count 77, no spurious RuntimeError).

## Iteration 3 (same session, user-requested, FINAL): planned window in the manifest + replay

User suggestion: "how about we also add the planned start date and end date on the
manifest.json?" This closed a REAL flaw in iterations 1-2: resume was defined against
the RETRY run's own window (`end_date = retry-now`), but a retry hours/days later has a
different window than the interrupted run, so its chunk-index->date mapping would not
match the already-pulled files. Index resume is only correct if the retry REPLAYS the
recorded window.

Design deltas (all incorporated into SKILL.md principle 9):
- Manifest payload (`_manifest_payload`) and the end-of-run `_write_manifest` now also
  carry `planned_start` / `planned_end` = tz-aware ISO datetimes of the loop's
  `start_date`/`end_date` (constant across all progress publishes of one run). Final
  manifest gains two informational keys; existing test asserting exact manifest key set
  must be extended.
- Resume resolution `_resolve_existing_chunks(progress_manifest, expected_chunks,
  data_days) -> _ExistingChunks(prior_uris, prior_rows, resume_start_index,
  planned_window)`: valid ONLY when `chunks` is an exact contiguous prefix 0..k-1 AND
  both date keys parse AND `planned_end - planned_start == data_days`. Any violation =>
  INVALID => fresh full run with a warning naming the rejected field (never resume on a
  corrupt manifest). `k == expected_chunks` => "already complete", raise.
- On resume the run ADOPTS the recorded window: `start_date/end_date = planned dates
  (astimezone(pipeline tz))` BEFORE deriving archive partition, dirs, and S3 prefixes
  (directory/prefix derivation must MOVE to after resolution in the function). Queries,
  window-index filenames, and the partition all match the original run; a September retry
  of an August-window failure writes the tail into `archive/2026/08/` next to prior
  chunks. Ordering: window settings -> resolution/adoption -> partition/dirs/prefixes ->
  seeding -> loop.
- LISTING FALLBACK REMOVED: `main()` no longer calls `S3Utils.list_objects` on
  `users_data/archive/...`. The manifest is the single source of truth (files alone
  cannot reveal which window they belong to). Legacy-run pickup therefore REQUIRES the
  operator backfill; no manifest => fresh run (logged warning). Task 4 helpers remain
  only to VALIDATE the manifest prefix (`first_missing(chunks, expected) == len(chunks)`).
- Manifest discovery: probe `artifacts/archive/{current month}/manifest.json` then
  `{previous month}/manifest.json` (pure helper `_progress_manifest_candidates`);
  404 (ClientError) on both => None => fresh. New-code runs publish into their (planned)
  end-month partition, which is at most one month before a prompt retry.
- Backfill spec updated: manifest MUST include `planned_start`/`planned_end` (ISO-8601
  with +07:00). Source `planned_end` from the failed ProcessingJob creation time
  (`aws sagemaker describe-processing-job --processing-job-name <job>` `CreationTime`,
  converted to Asia/Jakarta; fallback: CloudWatch log-stream start);
  `planned_start = planned_end - 90 days`. Off-by-minutes yields tiny boundary fuzz at
  one seam — acceptable one-off; code-written manifests are exact.
- Tests changed vs iteration 2: fixture uses run clock 2026-09-03 resuming an August
  planned window (2026-05-22..2026-08-20) to PROVE replay (first tail query date ==
  planned_start + k, files land in the adopted-month partition). New rejection tests:
  manifest without dates, wrong span (89 days), gapped chunks — each => fresh full run.
  Guard test fixed: ALL 78 tail windows non-empty completes with chunk_count 78 (old
  guard would raise 78 != 90); an EMPTY tail window still raises (empty-window stance).
- Residual hazards after iteration 3: manifests are last-writer-wins per partition key
  (self-correcting for sequential retries); pre-feature final manifests (no dates)
  auto-rejected; operator pre-flight `aws s3 ls | grep -c` still a cheap sanity check.

## Implementation record (2026-09-03, branch DWH-6032, commits on top of origin)

Implemented exactly per iterations 2-3. Commits (oldest first):
`51720a0` classifier helper; `3ea6a33` bounded WLM-abort retry
(`_run_redshift_query_with_retry`, 3 attempts, exponential backoff, module constants
`_RETRY_ABORT_ATTEMPTS`/`_RETRY_ABORT_BACKOFF_SECONDS`, no settings.toml key);
`2e4b2e5` chunk-key helpers (`_chunk_index_from_basename`, `_archive_chunk_key_index`,
`_first_missing_chunk_index`); `5b901e6` resume + progress manifest
(`_ExistingChunks`, `_parse_planned_datetime` [accepts date-only -> midnight pipeline
tz], `_resolve_existing_chunks`, `_manifest_payload`, `_accumulate_ads_text`,
`_ADS_TEXT_FILENAME`); `105fa64` flag wiring end-to-end (`--resume-from-archive`
container arg, `_progress_manifest_candidates` current+previous month probe,
`_read_prior_chunk_from_s3` adapter, `ParameterString resume_from_archive` on
GetUsersDataStep `job_arguments` + `Pipeline(parameters=...)` + CLI start override);
`de4e84d` GitLab CI. Local verification: `tests/pipelines/retraining/` 70 passed,
1 deselected (pre-existing `test_write_artifacts_publishes_recent_and_monthly_archive`
failure, confirmed on the clean tree; `test_opensearch.py::test_client_initialization`
also pre-existing). Ruff + ty clean on all touched files.

Deviations from the plan worth knowing:
- Container flag is a plain value arg (`--resume-from-archive` default `"false"`, truthy
  set check) because the pipeline ALWAYS passes the parameter value; `nargs='?'` was not
  needed. pipeline.py `main()` keeps `store_true` and maps it to
  `start(parameters={"resume_from_archive": "true"})`.
- Progress manifest is written+uploaded after EVERY non-empty chunk INCLUDING fresh
  runs (not only resumed tails) so a first interruption already leaves a resume point.
  Upload is `upload-then-unlink`, so end-of-run local manifests are gone; tests
  snapshot manifest contents inside the fake uploader at upload time.
- The empty-tail-window stance is preserved: relaxed guard still raises on a zero-row
  tail window (assumption: every daily window is non-empty).

Trigger path (the user runs pipelines from GitLab CI, not a local CLI):
`retraining_pipeline_prd` / `_stg` manual jobs gained variable
`RESUME_FROM_ARCHIVE` (default `"false"`); set it to `"true"` when running the job to
resume. Job script appends `--resume-from-archive` only when true, then
`python -m pipelines.retraining.pipeline upsert-and-start` -> pipeline parameter
override. DO NOT trigger the resume until an image built from this branch is
published (old image ignores the manifest -> silent full 90-day re-fetch);
`build_docker_prd` tags `latest-retraining` from `main`, so merge first.

Verified S3 state for the CURRENT prd interruption (operator backfill, 2026-09-03):
manifest at `s3://gandalf-prd/retraining/artifacts/archive/2026/09/manifest.json` with
`planned_start=2026-06-05T00:00:00+07:00`, `planned_end=2026-09-03T00:00:00+07:00`,
`chunks` 0000..0032 (33), `num_of_rows=15259340` (re-validated against the resume
contract: contiguous prefix, span == 90 days, keys named `planned_*`).
`users_data/archive/2026/09/` holds exactly chunks 0000..0032. Expected resume
behavior: adopt that window, fetch chunks 0033..0089 into the same partition, first
log line `data_start=2026-06-05, data_end=2026-09-03`. Earlier draft used
`data_start`/`data_end` keys and date-only values — both fixed in the uploaded
version; the validator rejects the old key names.

Pending (post-review): vault documentation of the change in
`bruh-vault/Works/Tickets/DWH-6032*` (plan Task 9; user's production-findings format:
evidence, root cause, shared fix, validation, rollback, redacted credentials), to be
written once the code is reviewed/deployed so it can carry real validation results.
