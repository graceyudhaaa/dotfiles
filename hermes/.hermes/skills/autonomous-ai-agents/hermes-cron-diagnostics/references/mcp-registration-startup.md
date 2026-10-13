# MCP Server Registration at Cron Startup

Observed case: blu-receipt cron job (toolsets `["coding", "google-workspace-personal"]`, task = Gmail receipts + vault files only) errored at startup while an unrelated, globally-enabled Datadog MCP had a dead OAuth token.

## Mechanism

- The scheduler's `run_job()` calls `discover_mcp_tools()` before constructing the job's AIAgent (cron/scheduler.py ~line 6633). That registers EVERY server under `mcp_servers` in config.yaml whose `enabled: true` (atlassian, google-workspace, datadog, google-workspace-personal, gitlab in this setup), regardless of the job's `enabled_toolsets`.
- Code comment marks MCP init "non-fatal on failure" (#4219), but it only guards `Exception`; the timeout/interrupt path raises `KeyboardInterrupt` (a BaseException) which escapes and errors the whole run: `cron.scheduler: Error processing job <job_id>: KeyboardInterrupt`, traceback landing in `run_job -> discover_mcp_tools -> register_mcp_servers -> _run_on_mcp_loop` (mcp_tool.py ~8487/8346/6134). `last_status` becomes `error`.
- Job-level `enabled_toolsets` is restrictive for tool VISIBILITY only. It never prevents registration/connection attempts of other enabled servers.
- Server failure shape differs by auth type: the remote OAuth server is the dangerous one. Its expired token ("Token refresh failed: 400") triggers the browser flow, which cannot run in a non-interactive/background context → `OAuthNonInteractiveError` ("MCP OAuth requires browser authorization but no interactive session is available... Run `hermes mcp login <server>` interactively"), and each attempt stalls registration. A server that fails fast (e.g. gitlab `404 MCPError: Not Found` from an org-level restriction) parks immediately and does not stall runs.

## Symptom pattern in errors.log

- Unrelated to any job: repeated `Token refresh failed: 400` + `OAuth flow error` + `MCP server 'datadog': ... parking ... (state: connected → parked)` roughly every 2–3 minutes — the parked server's self-probe loop plus per-session connection attempts at gateway/CLI/cron start.
- Job-side: the failing cron run shows NO task-logic errors; the only error is the scheduler KeyboardInterrupt traceback inside MCP discovery, timed near one of those datadog OAuth failures.

## Diagnosis shortcut

When a cron job's `last_status=error` and errors.log shows `Error processing job <id>: KeyboardInterrupt` with the traceback in `run_job -> discover_mcp_tools -> register_mcp_servers`, do NOT hunt for task/tool errors — audit the health of every enabled MCP server, starting with remote OAuth-based ones (e.g. https://mcp.datadoghq.com/v1/mcp). Correlate with nearby "Token refresh failed"/"OAuthNonInteractiveError" lines and token-file mtimes.

## Remedies

- Re-auth interactively, then reload the gateway (restarting only a CLI session does not reload the gateway): `hermes mcp login <server>`.
- Or stop cron (and every session) from touching it: set `enabled: false` under that `mcp_servers.<server>` entry in config.yaml and reload the gateway. Side effect: interactive sessions lose those tools until re-enabled. There is no per-cron or per-toolset exclusion of a single MCP server from registration.
- If the server is only needed during active work, treat enable/disable as an on-demand toggle rather than always-on.

## Redaction

Do not quote OAuth tokens, refresh values, or auth URLs with embedded credentials in reports; reference the server name and the error class only.
