---
name: mcp-server-integration
description: "Use when connecting local or remote MCP servers to Hermes securely."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [mcp, hermes, integrations, oauth, least-privilege, credentials]
---

# Secure Local and Remote MCP Server Integration

## When to Use

Use this skill when a user wants to add, authenticate, test, troubleshoot, or remove a local stdio or remote MCP server in Hermes Agent. It covers stdio, HTTP/Streamable HTTP transports, and least-privilege credential handling.

## Required workflow

1. Load Hermes' native MCP reference before making configuration changes. Treat the installed Hermes CLI and the provider's official documentation as the sources of truth.
2. Inspect the current configuration without exposing secrets:
   ```bash
   hermes mcp list
   hermes mcp add --help
   ```
   Check for an existing server with the same name before adding one.
3. Find the provider's official MCP endpoint and authentication model. Prefer the provider's official HTTP/Streamable HTTP endpoint over an unofficial stdio wrapper when both are available.
4. Decide the minimum permissions before starting OAuth. Do not approve a generic OAuth request containing write, admin, sudo, runner, registry, or other unrelated scopes when the user requested read-only access.
5. Add the server with the Hermes CLI rather than hand-editing YAML:
   ```bash
   hermes mcp add NAME --url https://HOST/path --auth oauth
   ```
   Use `--auth header` only when the provider documents bearer/API-token authentication and the token has been created with least-privilege scopes.
6. Keep credentials out of chat messages, shell history, config snippets, and copied tool output. If a CLI prompts for a token, have the user enter it through a local secure terminal prompt or another approved secret mechanism; never ask them to paste it into the conversation.
7. Complete browser-based OAuth only after confirming the requested scopes. If the OAuth flow is too broad, stop it and switch to a read-only provider token or a pre-registered OAuth client whose scopes are explicitly constrained.
8. Verify the connection with:
   ```bash
   hermes mcp list
   hermes mcp test NAME
   ```
   A saved configuration or an HTTP 401/403 response is not a successful connection. Confirm that tools are discovered and that a harmless read-only operation works before reporting success.
9. Report the exact state: configured, authenticated, tool discovery succeeded/failed, and permission limitations. Do not claim connection success if authentication was not completed.

### GitLab-specific verification boundary

For GitLab.com, use the documented endpoint `https://gitlab.com/api/v4/mcp` (replace the host for Self-Managed/Dedicated). A GitLab personal access token can be valid for the REST API while MCP access is unavailable: do not treat a successful `/api/v4/user` check as MCP authentication or tool discovery. A 404 or session-termination response from the MCP endpoint should be reported as an unverified or provider-blocked MCP connection, not success; check GitLab-side MCP prerequisites for the top-level group or instance first.

Hermes header auth can save a bearer token entered through its local prompt to `.env` and create an MCP entry, but a saved/enabled entry is only configuration. Run `hermes mcp test NAME` after provider-side prerequisites are satisfied, then restart Hermes because MCP discovery occurs at startup. GitLab’s current official MCP documentation emphasizes OAuth/Dynamic Client Registration; if bearer-token setup does not produce a successful handshake, use a provider-supported OAuth setup with reviewed scopes rather than claiming the PAT works for MCP.

## GitLab merge-request review

When the user asks to check or explain a GitLab merge request, use the connected GitLab MCP server for a read-only review before drawing conclusions. Retrieve MR metadata, the complete diff and changed-file list, discussions and unresolved threads, approvals, mergeability, and pipeline jobs. Distinguish `can_be_merged` from readiness: `detailed_merge_status: discussions_not_resolved` or `blocking_discussions_resolved: false` means the MR is still blocked even without conflicts. Treat jobs in `manual` state as unexecuted; do not present locally claimed tests or lint results as GitLab CI verification. Explain security-scanner findings by package, installed version, fixed version, severity, and whether the finding is an unresolved blocking discussion. See `references/gitlab-mr-review.md` for the reusable checklist and REST fallback endpoints.

## Local stdio servers with provider-enforced read-only mode

For a local MCP implementation that exposes an explicit read-only switch, enforce least privilege in the server launch arguments rather than relying only on agent instructions. For example, a Google Workspace server can be launched with `uvx workspace-mcp --read-only`; this makes the server request read-only scopes and omit write-capable tools. Keep the provider-specific command, discovered-tool count, and authentication notes in `references/google-workspace.md`.

When using `hermes mcp add` with a stdio server, `--args` consumes the remainder of the command line, so every child-server flag must appear after `--args` and no Hermes option may follow it. Review the discovered tools before accepting the interactive enable prompt; then verify both `hermes mcp list` and `hermes mcp test NAME`. Discovery can succeed before user authentication, so report tool discovery and Google-account authentication as separate states.

## Authentication and least privilege

- OAuth scope names and behavior are provider-specific; do not infer that an OAuth flow is read-only from its transport alone.
- A bearer token should be supplied through Hermes' supported credential path, not embedded in a YAML example or a chat response.
- For read-only requests, explicitly separate repository-reading scopes from API metadata scopes. Add only the categories the requested tools need.
- If the MCP server itself requires a special scope (for example, an MCP-specific scope), retain that scope while removing unrelated write/admin scopes.

## Common pitfalls

- `hermes mcp add` may try discovery immediately. A 401 means authentication is missing, not that the endpoint is invalid.
- An OAuth flow can be technically valid but unsafe for the requested task if its generated scope list is broader than necessary.
- Killing an interactive add flow can leave no server entry. Re-run `hermes mcp list` before attempting login or reauthentication.
- Remote MCP configuration changes generally require restarting Hermes before tools appear in an already-running agent process.
- Provider feature flags, group settings, or instance policies may block an otherwise correct endpoint; verify those prerequisites in the provider documentation.

## Provider-specific references

- GitLab official endpoint, OAuth scope warning, and read-only connection notes: `references/gitlab.md`.
