---
name: hermes-session-capability-diagnostics
description: "Use when Hermes tools are missing from a session."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [hermes, tools, toolsets, session, runtime, diagnostics, filesystem]
    related_skills: [hermes-agent, mcp-server-integration]
---

# Hermes Session Capability Diagnostics

Diagnose missing Hermes capabilities without confusing skill availability, local configuration, and the tool manifest exposed to the current session.

## When to Use

Use when a task requires a tool that is not visible, especially `terminal`, `file`, browser, MCP, or external integrations, or when the user says they already enabled a tool and restarted Hermes.

## Core Distinction

Three separate layers can affect availability:

1. **Skill layer** — procedural instructions loaded with `skill_view`; skills do not grant tools.
2. **Hermes configuration layer** — local toolsets enabled with `hermes tools` and profile configuration.
3. **Session/runtime layer** — the actual tool manifest injected into the current conversation by the host. A configured tool can still be absent here.

Always inspect the actual current-session tool manifest first. Do not infer availability from installed skills or from the user's claim that a toolset is enabled.

## Procedure

1. Identify the exact missing capability and whether the task requires read-only access or writes.
2. Check the current session's exposed tools before starting the dependent task. If the required tool is absent, do not fetch remote data or begin a partial workflow.
3. If shell access exists, inspect the active profile with `hermes tools` and `hermes doctor`. For MCP specifically, also run `hermes mcp list`; use `${HERMES_HOME:-$HOME/.hermes}` to resolve the profile home.
4. If the needed MCP server is configured/enabled but its tools are absent from this conversation's manifest, run `hermes mcp test NAME` before concluding the integration is unavailable. Distinguish four states: configured, authenticated, tools discovered by the MCP client, and exposed in the current session. A missing dynamic tool in `tool_search` alone does not prove that no server is configured.
5. If `hermes mcp test NAME` reports that browser OAuth authorization is required, follow the secure authentication workflow in `mcp-server-integration`: review scopes and least privilege first, then use `hermes mcp login NAME` in an interactive session only when the user has authorized the access. Never paste OAuth codes, redirect URLs, or tokens into chat. Re-run `hermes mcp test NAME` and confirm both connection success and the discovered-tool count.
6. If the server is authenticated and discovers tools but the current conversation still does not expose them, use a fresh Hermes process/session with the same active profile so MCP startup discovery runs again. Do not guess tool names or prematurely ask the user for exports; discover the tools and execute a harmless read-only operation before resuming the original task.
7. Only after verifying configuration, authentication, discovery, and session exposure should you explain a remaining host/session allowlist limitation. Give the smallest recovery action, and do not repeatedly tell the user to reload skills or repeat local restarts when the current conversation's manifest cannot change.
8. Resume the original task after the required access path is verified; verify results with the same tool class that performed the read or write.

## Safety and Communication

- Never claim that a configuration change took effect without observing the tool in the current session.
- Never claim a local file was read, written, or verified when filesystem tools are absent.
- Keep the diagnosis concise when the user is frustrated; distinguish what the user can change locally from what the current agent runtime can change.
- Do not encode a temporary missing-binary, credential, or installation failure as a permanent capability limitation.

## References

- `references/session-tool-exposure.md` — concise decision table for configuration versus current-session visibility.

## Related Skills

- `hermes-agent` — protected Hermes configuration and troubleshooting reference.
- `mcp-server-integration` — adding and authenticating MCP servers securely; use its scope-review workflow before OAuth.
- `jira-to-obsidian-ticket-sync` — example workflow that must gate remote fetches on local filesystem capability.
