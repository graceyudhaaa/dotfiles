# Environment-specific query bounds

For retraining extraction pipelines where a calendar window is too large for staging, keep the production time-window contract but add optional SQL bounds controlled by environment settings.

## Contract

- Add optional `max_users` and `max_rows` arguments to the reusable query builder; `None` means uncapped for environments that do not configure limits.
- Apply the user bound before expensive historical-event joins. Select distinct user IDs deterministically by latest activity, then join back to the candidate rows to retain all relevant platform records for the selected users.
- Apply the row bound to the final result only after deterministic ordering (for example, latest event timestamp, user ID, and event rank). This makes repeated staging runs reproducible.
- Read bounds in the processing task from environment-scoped configuration and pass them explicitly to every query chunk.
- Keep the limits in `[stg.retraining]` (for example, `max_users = 100`, `max_rows = 10000`) rather than changing PRD defaults implicitly.

## Verification

Test both the bounded and default query-builder paths. Assert that the bounded SQL contains the distinct-user selection, the expected user and row limits, and deterministic ordering; assert that the default path has no `LIMIT`. Add a task-level test that captures the generated query and verifies the configured bounds are forwarded. Run the focused extraction tests, Ruff, ty, and `git diff --check`.

Do not claim a live Redshift result from SQL-string tests; they verify query construction and configuration propagation only. If row volume still exceeds staging capacity, tune the configured row cap or reduce the active-user cap rather than silently changing the production window.