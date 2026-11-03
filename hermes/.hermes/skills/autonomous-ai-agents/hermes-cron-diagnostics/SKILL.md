---
name: hermes-cron-diagnostics
description: "Use when investigating Hermes cron failures."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [hermes, cron, scheduler, debugging, executions, providers]
---

# Hermes Cron Diagnostics

Use this skill when a Hermes scheduled job is reported as failed, when a cron run needs forensic diagnosis, when a job reports success but produced no expected output (silent no-op vs hidden miss), or when a scheduled task should be rerun and verified. The goal is to determine what the run actually did and why, not merely repeat the current job status.

## Core distinction

A cron job ID identifies the durable schedule. An execution ID identifies one firing of that schedule. The job summary may show the latest successful run even when an earlier execution failed. Always inspect execution history before concluding that a job is healthy or failed.

"Ran but nothing happened" is a separate symptom class from "failed." A job whose prompt permits `[SILENT]` returns exactly that when it finds nothing new; the scheduler records `ok` and skips delivery, so a successful run can legitimately produce no output and no data writes. Before debugging a no-op, establish whether the run genuinely looked at its source and found nothing new, or never reached its source. For import-style jobs the decisive check is usually read-only verification against the external source itself (see `references/silent-noop-forensics.md`).

## Workflow

1. Load the Hermes Agent guidance and the relevant task skill, if the job has one.
2. List cron jobs with the cron tool. Confirm the target by exact job ID and record its name, schedule, enabled state, last status, and last run time.
3. Inspect persisted execution history for that job. Prefer Hermes's execution-history interface when available; otherwise inspect the active profile's cron execution store using read-only tooling. Capture execution ID, status, claimed/started/finished timestamps, and stored error.
4. Correlate the failed execution ID or timestamp with the active-profile agent and error logs. Search narrowly first using the job ID, execution/session ID, and timestamp; include rotated logs when the active log has rolled over.
5. Reconstruct the failure chain in time order:
   - model/provider API errors and retry counts;
   - fallback-provider activation;
   - tool errors such as authentication or permission failures;
   - scheduler interruption, timeout, or process failure;
   - whether the task reached its write and verification phases.
6. Inspect any request dump or persisted failure artifact associated with the execution. Redact credentials and account identifiers in the report. Treat a request dump's `reason` and the final log error as evidence, not as interchangeable fields.
7. Separate root cause from contributing symptoms. For example, a rate-limit event can trigger provider fallback, while later connection failures can be the terminal cause; report both with the causal sequence.
8. Check whether the job subsequently succeeded. Do not infer recovery from a successful manual action; verify the recorded execution status and completion timestamp.
9. If the user explicitly asks to rerun, invoke the cron run action using the exact job ID. Report that it is running in the background if the tool returns asynchronously; do not claim completion until a finished execution record or delivered outcome exists.
10. For receipt-import jobs, confirm that a failure did not advance the checkpoint unless the job's own verification and atomic-update protocol says it did. Never modify the checkpoint merely while diagnosing.

## Reporting format

Give a concise evidence-based report:

- Target: job name and job ID; identify the specific execution ID if available.
- Timeline: start and finish times with timezone.
- Root cause: the terminal failure and the preceding provider/tool failures.
- Impact: whether the task reached data writes/verification; avoid assuming files changed.
- Recovery: later successful execution, or rerun status if explicitly requested.
- Next action: only if supported by the evidence (for example, reauthenticate the configured personal Gmail connection or address provider quota).

## Pitfalls

- Do not treat the durable job ID as a run/execution ID.
- Do not rely only on `last_status`; it can describe a later run.
- Do not call a run successful because the scheduler accepted it; background execution still needs a completed outcome.
- Do not attribute a failure solely to the last visible error when an earlier provider rate limit caused fallback or a scheduler interrupt ended the original attempt.
- Do not expose API keys or OAuth material from request dumps/logs, even when already redacted partially by Hermes.
- Do not treat an `ok`-status run with no output as a failure. `[SILENT]` responses are protocol, not failure; confirm with a ground-truth check against the job's external source before claiming the job missed data.
- Do not judge a run by log-warning volume. Message-sanitization noise ("Could not uniquify duplicate tool call id", "Removed duplicate tool call", empty-arg tool errors) can dominate a session whose core tool calls still completed and whose conclusion was correct. Judge by whether the run's essential tool calls (e.g., the Gmail search + content fetch) actually completed.
- Do not trust a checkpoint's recorded completion timestamp over its file mtime, or vice versa; the run's self-reported time and the atomic write time can differ by a minute or more.
- Do not turn one machine's missing credential or transient network outage into a general claim that a provider or tool is unsupported.
- Do not assume a job's `enabled_toolsets` gates MCP server registration. Every cron run registers ALL globally enabled `mcp_servers` from config.yaml during startup (`discover_mcp_tools()` inside the scheduler's `run_job`), before the job's agent is built — the allowlist only limits which registered tools the agent may call, it does not stop the connection attempt. A job can therefore be killed by an unrelated MCP server whose OAuth token is dead (refresh 400 → OAuthNonInteractiveError in the non-interactive cron context). See `references/mcp-registration-startup.md`.

## Supporting detail

See `references/provider-fallback-forensics.md` for a compact example of correlating execution records, rotated logs, and request dumps without exposing secrets.

See `references/mcp-registration-startup.md` for the full trace of an unrelated globally-enabled MCP server (Datadog, dead OAuth token) blocking and killing a Gmail+file cron job at startup.

See `references/silent-noop-forensics.md` for the recipe that proves whether an import job's "ok, nothing imported" run was a correct no-op or a hidden miss: output artifacts to read, session correlation, and read-only ground-truth verification against the source (Gmail message IDs vs vault CSV).
