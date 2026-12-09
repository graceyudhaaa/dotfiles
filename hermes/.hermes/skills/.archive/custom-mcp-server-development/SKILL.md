---
name: custom-mcp-server-development
description: "Use when a service lacks MCP and needs a custom adapter."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [MCP, API adapters, GraphQL, REST, stdio, Hermes]
    related_skills: [mcp-server-integration]
---

# Custom MCP Server Development

Build and verify a focused MCP server for a service that does not publish an official MCP implementation. Treat this as an adapter project: expose a small set of useful service operations through MCP, use the service's supported interface, and configure the local agent to launch the adapter.

## When to use

- A user asks to make a service available to an MCP-capable agent, but no suitable official MCP server exists.
- An existing MCP server is missing a specific capability and a small adapter is justified.
- The service exposes a documented REST, GraphQL, SDK, or CLI interface that can be wrapped as MCP tools.

For installing/configuring an already existing MCP server, use `mcp-server-integration`; this skill covers authoring the adapter itself.

## Workflow

1. **Identify the supported interface.** Prefer an official API/SDK over browser automation or reverse-engineering. Check the service's official docs for endpoints, authentication, rate limits, pagination, and API terms. Do not invent endpoints or infer write access from read access.
2. **Set the smallest useful scope.** Start read-only unless the user specifically requests changes. Separate public/unauthenticated reads from account-specific access and writes. For authenticated operations, use the minimum scopes and the service's supported credential flow. Never ask the user to paste a secret into chat or put credentials in source code.
3. **Define MCP tools around user tasks.** Give each tool a clear name, concise description, validated arguments, bounded result sizes, and explicit error behavior. Prefer a few stable tools over a thin wrapper for every API endpoint. Validate enum values, required strings, numeric IDs, limits, and pagination before making requests.
4. **Implement the adapter.** For a local Hermes integration, a stdio server is usually the simplest. Use a maintained MCP SDK (for Python, `mcp.server.fastmcp` is a compact option), keep protocol messages on stdout and diagnostics on stderr, set network timeouts, parse API errors, and avoid returning secrets. Put the server in a stable path under the active Hermes home or project. Ensure dependencies are available in the exact interpreter used by the configured command.
5. **Test service calls independently.** Exercise at least one real, harmless API operation with the adapter's runtime and verify the response shape. For a read-only adapter, use a public search or metadata lookup when available; do not make test writes against a real account.
6. **Register with Hermes using supported commands.** First inspect `hermes mcp list` for duplicates and `hermes mcp add --help`. Add the local server with its absolute interpreter and script path, for example:
   ```bash
   hermes mcp add NAME --command /absolute/path/to/python --args /absolute/path/to/server.py
   ```
   The `--args` option consumes the remaining command line, so put it last. Review the discovered tool names/descriptions and enable only the intended tools. If `hermes mcp add` prompts for confirmation, complete that prompt explicitly; a noninteractive invocation may cancel without saving.
7. **Verify the complete path.** Run `hermes mcp list` and `hermes mcp test NAME`; verify server connectivity and discovered tools. Also exercise a harmless live API operation. A saved config or successful MCP handshake alone does not prove the upstream API works. Restart/start a new Hermes session after configuration because MCP discovery happens at startup.
8. **Report boundaries accurately.** Distinguish implementation, configuration, MCP handshake/tool discovery, and upstream API verification. State whether authentication was completed, whether tools are read-only, and any limitations. Do not claim that account-specific/private data or writes work unless those paths were actually tested with the user's authorization.

## Implementation guidelines

- Keep API-specific queries and field selections minimal and versionable; avoid brittle dynamic query construction from untrusted input.
- Use documented browser-like headers only when required by the provider; do not falsify identity or bypass access controls.
- Respect provider rate limits. Bound page sizes and consider pagination for large collections.
- Handle nulls and optional fields explicitly; upstream schemas often contain nullable metadata.
- Return structured data with stable keys. Translate provider errors into useful, bounded messages without exposing tokens or full sensitive payloads.
- Keep secrets out of YAML examples, logs, source control, and shell history. Use the supported secret storage mechanism for the active agent profile.
- Do not silently add write tools just because the upstream API supports them; review every tool before enabling it.

## Reference

See `references/anilist-adapter.md` for a verified example wrapping AniList's public GraphQL API as three read-only stdio tools, including the live-query and Hermes verification steps.