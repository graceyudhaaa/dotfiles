# Silent no-op forensics: "cron ran ok but added nothing"

Worked example: job d188ba7ae5e3 (Daily blu receipt sync, Gmail -> Obsidian vault) reported `last_status: ok` after a manual `hermes cron run`, but no transaction note was added. User expected a receipt for a purchase made that day.

## Symptom class

Job summary shows `ok`, user sees no output/entry, and suspects the job is broken. Two very different causes:

1. CORRECT NO-OP: the job ran, looked at its source, found nothing new, and returned `[SILENT]` (its prompt's protocol for "nothing new"). Scheduler logs "agent returned [SILENT] - skipping delivery" and records ok. No data writes is the expected outcome.
2. HIDDEN MISS: the run never actually reached/queried its source (startup failure, dead credential, tool-loop collapse), yet still ended in a text response the scheduler counted as ok.

## Evidence chain (in order)

1. Cron list: confirm job config, schedule, `last_run_at`, `last_status`. Note `deliver: local` means output goes to a file, not a message.
2. Persisted run outputs: `~/.hermes/cron/output/<job_id>/<run-timestamp>.md` — one per firing. The final `## Response` section shows `[SILENT]` (a run that imported data shows a real report). Do not infer from `last_status` alone which firing did what.
3. Usage audit: `~/.hermes/cron/usage_audit.jsonl` — per firing: ts, `response_silent` bool, duration_ms, error. Silent + no error + ok status = no-op candidate. Multiple manual fires of the same job appear as separate rows.
4. Session logs: search agent.log for the session id `cron_<jobid>_<YYYYMMDD>_<HHMMSS>` (timestamp = session start). Determine whether the run's ESSENTIAL tool calls completed — e.g. `mcp__google_workspace_personal__search_gmail_messages completed (...)` and `get_gmail_messages_content_batch completed (...)` — versus only failing/sanitization noise.
5. The job's own state/checkpoint file (import jobs): `last_sync_completed_at`, `last_synced_transaction_date`, and often a notes field describing searched range + fetched/deduped/new counts. Compare the checkpoint's recorded completion time against the file's mtime — they can differ by a minute (self-reported vs atomic write).

## Decisive ground-truth check (read-only)

For a Gmail->vault receipt job, verify against Gmail itself, never against the job's claims:

- `search_gmail_messages(query="from:<sender> after:<checkpoint-date>", include_headers=true, user_google_email=<personal-account>)` — enumerate what the source ACTUALLY has since the last synced transaction date.
- Broaden to `from:<domain> after:...` and keyword queries to rule out a different sender address for the same service.
- Sanity-check API visibility itself: `newer_than:1d` should return unrelated recent mail. If today's mail is visible but no receipt from the target sender exists, the absence is real, not an API staleness artifact.
- Cross-check every returned message ID against the vault's dedupe key (normalized CSV `gmail_message` column or note frontmatter): one hit each = vault fully in sync.

## Typical verdicts

- Newest source message predates/equals the last synced date, and all IDs are present in the vault: the no-op was CORRECT. If the user expected today's purchase, its receipt email simply has not arrived yet (blu sends it asynchronously); the next scheduled run or another manual run picks it up because the checkpoint search starts at the last synced date with overlap. Do not "fix" the job.
- A source message newer than the checkpoint is missing from the vault: real miss — then debug the run's tool sequence (did search/fetch complete? was pagination followed? was the dedupe scan complete?).

## Noise that is NOT failure

In the worked example both afternoon sessions logged heavy `agent.message_sanitization` warnings ("Could not uniquify duplicate tool call id", "Removed duplicate tool call: read_file/search_files", tool_call with no `name`, empty-path read_file, NoneType terminal args, blocked execute_code). Despite that, each run completed a real Gmail search + content fetch and reached a correct conclusion. Treat sanitization/argument-repair logs as noise unless the essential source-querying tool call itself failed or the run ended before reaching its write/verification phase.

## Report framing for the user

State plainly: job is healthy, the run was a correct silent no-op, and the expected entry will appear once the source email arrives (or is already there if a real miss). Offer the concrete next action (re-run now / wait for schedule) rather than a fix.
