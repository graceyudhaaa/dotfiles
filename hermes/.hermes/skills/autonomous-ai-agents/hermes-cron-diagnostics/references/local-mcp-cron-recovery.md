# Local Files + MCP Cron Recovery

Use this when a cron job needs both local vault/repository access and an MCP integration.

1. Verify all three layers: `agent.disabled_toolsets`, `platform_toolsets.cron`, and the job's `enabled_toolsets`.
2. If configuration changed, restart the long-running Hermes gateway from a separate shell; restarting only a CLI session does not reload the gateway.
3. If direct `file`/`terminal` entries still do not appear in the cron agent, pin the owning composite bundle (normally `coding`) together with the required MCP server, and ensure the composite is not globally disabled.
4. Inspect the saved cron output, not only scheduler status. Confirm actual Gmail/API calls, file reads/writes, verification, and checkpoint changes.
5. For receipt imports, leave the previous checkpoint unchanged unless write and verification completed successfully.

This captures the validated recovery path from a run where Gmail became available before local file tools, followed by a successful run after the composite bundle was enabled.