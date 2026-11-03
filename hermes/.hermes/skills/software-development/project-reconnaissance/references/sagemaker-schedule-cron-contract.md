# SageMaker EventBridge schedule (PipelineSchedule) contract

When a SageMaker pipeline repo uses `sagemaker.workflow.triggers.PipelineSchedule`,
the schedule expression lives in the pipeline module (typically inside a
`_configure_production_schedule(pipeline)` helper attached after `upsert()`).
Changing "when the pipeline runs" is a schedule-expression change plus a
test/doc change, not a GitLab CI change — GitLab trigger jobs in these repos are
manual and do not carry the cadence.

## Expression rules (SageMaker SDK v2, EventBridge Scheduler)

- `PipelineSchedule` accepts exactly one of `at=`, `rate=(value, unit)`, or
  `cron="<expr>"`; passing more than one raises TypeError.
- `cron` uses the EventBridge 7-field form: `minutes hours day-of-month month
  day-of-week year` — e.g. `"0 1 * * ? *"`. The day-of-week field MUST be `?`
  when day-of-month is `*` (and vice versa); plain `*` in both is invalid.
- EventBridge expressions are ALWAYS UTC. Convert local time first: WIB is
  UTC+7, so 08:00 WIB = 01:00 UTC, cron `"0 1 * * ? *"`. Note WIB has no DST,
  but a fixed UTC hour would drift if a target zone ever adopted DST.
- `resolve_schedule_expression()` is public and renders `cron(...)` — usable in
  a test to assert the final EventBridge string.
- Keep the schedule name (e.g. `<pipeline>-daily`) stable; only the expression
  changes.

## TDD pattern (proved out in the playstore-review repo)

1. Patch the existing contract test first: swap
   `assert schedule.rate == (1, "day")` for
   `assert schedule.cron == "0 1 * * ? *"`.
2. Run the focused test and confirm RED (`cron is None` while the code still
   sets `rate`).
3. Change only the `PipelineSchedule(...)` call to
   `cron="0 1 * * ? *"` (with a UTC-conversion comment), run focused test GREEN,
   then the full suite.
4. Update the README section that documents the schedule cadence in the same
   commit (stale `rate(1 day)` docs will otherwise contradict the code).

## Deployment caveat

Changing the definition does NOT re-time an already-attached EventBridge
schedule. The new cadence takes effect only on the next explicit `upsert`
(manual GitLab trigger job) — call this out in the final report. Also verify
`git diff-tree --no-commit-id --name-status -r HEAD` after committing; these
repos use conventional commits (`feat:`) for version bumping in CI.
