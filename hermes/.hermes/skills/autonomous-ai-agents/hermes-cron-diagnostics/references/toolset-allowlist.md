# Cron Toolset Allowlist and Session Capability Checks

When a cron job depends on local files plus an MCP integration, inspect `enabled_toolsets` before treating the failure as an authentication or task-logic problem.

- A non-empty job-level `enabled_toolsets` list is restrictive.
- Adding `google-workspace-personal` does not restore omitted built-in toolsets such as `file` or `terminal`.
- If the job needs the normal tool inventory, clear the job-specific allowlist through the cron update interface with an empty toolset list; alternatively include every required built-in and MCP server toolset explicitly.
- Verify the saved job configuration, rerun the exact job ID, and inspect the saved report. Scheduler status `ok` alone is insufficient: the report must show Gmail search, file discovery, writes, and verification completed.
- Keep the personal Gmail account explicit in the job prompt/tool calls when the integration requires `user_google_email`; do not substitute another personal or work account.
