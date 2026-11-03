# Datadog MCP trace-to-source and safe hotfix workflow

Use this when a production error inventory should lead to a source-level fixability review.

## 1. Verify access before declaring the integration unavailable

- Check the configured server with `hermes mcp list`, then test the named server with `hermes mcp test datadog`.
- If the test requests browser OAuth, use `hermes mcp login datadog` in an interactive foreground session and approve the requested access; do not paste tokens into chat. Re-test after authorization.
- The running agent's tool catalog and the local Hermes MCP registry can differ. If the CLI test succeeds but tools are not exposed in the current turn, use an authenticated fresh Hermes context/tool registry rather than concluding there is no Datadog connector.
- Use read-only queries for investigation. Keep trace IDs and timestamps, but do not copy customer payloads, credentials, auth headers, or sensitive request fields into notes.

## 2. Build a bounded, honest inventory

- Resolve the exact UTC start/end timestamps and query the requested service across all environments unless the user specifies an environment.
- Search logs and APM separately. Query both raw error logs and error patterns where available; query error spans and HTTP 5xx server spans separately.
- Record query, time range, environment, index/archive coverage, pagination/`has_more`, retention limits, and returned bucket counts. An empty log result is not proof that APM had no errors, and an empty query over expired telemetry is not proof that no errors occurred.
- Aggregated span counts count spans, not necessarily distinct requests. One trace can contain several error spans. Use root/server spans or distinct trace IDs to estimate unique request failures; do not add overlapping error-span and 5xx counts as if independent events.
- Normalize volatile values (thread IDs, memory addresses, request IDs) only when they do not change the underlying error signature. State the normalization and retain raw-bucket counts so the report remains auditable.

## 3. Map a representative trace to the deployed code

- Fetch a representative trace and record the exception, route/status, timestamp, service, environment, deployed `version`, and application stack frames.
- Inspect the matching deployed commit with `git show <version>:<path>` when the object is available. Do not assume the current checkout or current branch matches the running image.
- Trace the failing call through its caller and data/context source. Distinguish the original exception from a follow-on logging or error-handler failure.
- Form and test the smallest falsifiable root-cause hypothesis. Do not treat correlation (for example, gevent plus thread-local state) as proven without a reproduction of the actual boundary.

## 4. Keep multi-tenant database fixes tenant-safe

When a request-scoped ORM write fails in a database router, inspect the exact write stack, how the validated tenant/site code reaches the logger/model, and how router context is propagated. If the specific writer already owns a validated tenant code, an explicit alias on that write (for example, `.using(db_resolver_writer(site_code))`) can avoid relying on ambient request-local state. Confirm the alias is registered and the supplied tenant comes from the validated request/domain object.

Never fix `None + str` by stringifying `None` or blindly falling back to a default tenant: that can route a write to another tenant's database. An explicit alias for one proven write is not a general fix for all router context or connection thread-affinity failures; state that boundary precisely.

A fast, database-free regression test can mock the model manager and assert that the write uses the expected alias and invokes `create` on the selected queryset. Run it RED before implementation and GREEN afterward. Keep the tested assertion tied to the observed stack path, not merely to a helper's string concatenation.

## 5. Protect existing work and name hotfix branches from live remote state

- Before switching branches, inspect `git status --short --branch`, current `HEAD`, and the relevant diff. Do not discard, stash, or carry unrelated uncommitted work into a new hotfix.
- If the checkout is dirty and the user requests a separate branch, preserve it with a separate Git worktree. Initialize only the required submodules for tests; verify the original checkout remains unchanged.
- If the user explicitly requests sequential remote branch numbering, inspect live refs with `git ls-remote --heads origin 'refs/heads/<PREFIX>-*'`, identify the highest numeric key, and distinguish numeric branches from nonnumeric suffixes. Do not infer a ticket number or increment unless the user authorizes that convention. Check the chosen branch does not already exist and base it on the intended current remote branch (usually `origin/main` for a hotfix).
- Creating a local branch/worktree is not a commit, push, or MR. Do not perform those delivery actions unless requested.

## 6. Verify and report in separate layers

- Run the focused regression test first, then relevant broader tests when their database/runtime prerequisites are safe.
- Run Ruff and type checking separately, plus `git diff --check`; report exact results and whether a full suite/live database/STG run was performed.
- Read back any external Datadog/vault write when applicable. A passing unit test proves the code path invokes the intended API; it does not prove production telemetry has cleared or a database write succeeds in the deployed runtime.
- Report the local branch/worktree path, files changed, whether the branch is committed/pushed, remaining error classes, and any telemetry retention gaps.