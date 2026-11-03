---
name: hermes-capability-gating
description: "Use when locking down or selectively enabling Hermes tools."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [hermes, configuration, tools, skills, permissions, lockdown, MCP]
---

# Hermes Capability Gating

Use this skill when a user wants Hermes to start with no tools or skills, to operate as an explicit opt-in agent, or to disable external integrations without deleting their configuration.

## Core approach

1. Inspect the active profile first with `hermes tools list`, `hermes skills list`, and `hermes config check`.
2. Apply configuration through `hermes config set` and supported Hermes commands. Do not hand-edit `config.yaml`.
3. Disable toolsets in two layers when a true lockdown is requested:
   - Disable normal toolsets with `hermes tools disable ...`.
   - Set `agent.disabled_toolsets` to every known toolset. This hard suppression wins over default and platform recovery paths, including non-configurable toolsets such as `kanban`.
4. Disable each installed skill by populating `skills.disabled`. If the user wants bundled skills not to return during updates, run `hermes skills opt-out`; this preserves existing files unless removal is explicitly requested.
5. Disable each configured MCP server with `hermes config set mcp_servers.<name>.enabled false`.
6. Verify the resulting state with `hermes config get agent.disabled_toolsets`, `hermes skills list --enabled-only`, and `hermes config get mcp_servers`.
7. Tell the user that tool changes apply only after `/reset` or a new Hermes process; this protects prompt caching and means the current conversation may still expose its original tools.

## Explicit opt-in behavior

When all capabilities are disabled, ask the user before enabling or using a capability. The user must enable it explicitly, for example:

- `hermes tools enable terminal`
- `hermes tools enable web browser`
- `hermes tools enable memory`

After enabling, a new session/reset may be required. Do not silently broaden the enabled set merely because a task would be easier with more tools.

## Scope and preservation

"Turn off" means disable, not uninstall: preserve existing skill files, MCP definitions, credentials, and model configuration unless the user separately requests deletion or credential cleanup. Keep the change scoped to the active profile; resolve paths through the active `HERMES_HOME`.

## Pitfalls

- `hermes tools list` reports ordinary toolset enablement and may still display configured MCP servers as present; verify MCP `enabled: false` flags and the hard-suppression list separately.
- Disabling the `clarify` toolset is consistent with a literal all-tools lockdown, but the assistant can still ask a plain conversational question; re-enable `clarify` only if the user wants the structured clarification tool.
- `hermes skills opt-out` stops future bundled-skill seeding but does not disable or delete already-present skills by itself; maintain the `skills.disabled` list for the current installation.

## Reference

See `references/lockdown-verification.md` for the tested command pattern and verification checklist.
