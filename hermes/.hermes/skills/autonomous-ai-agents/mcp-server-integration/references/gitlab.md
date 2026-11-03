# GitLab MCP reference

Source checked: GitLab Docs, “GitLab MCP server” at https://docs.gitlab.com/user/model_context_protocol/mcp_server/

## Official endpoint

- GitLab.com: `https://gitlab.com/api/v4/mcp`
- GitLab Self-Managed/Dedicated: `https://<gitlab-host>/api/v4/mcp`
- GitLab documents HTTP transport as the recommended option. The stdio alternative uses `mcp-remote` and requires Node.js 20+.

## Provider prerequisites

GitLab’s documentation says MCP access may need to be enabled for the top-level group on GitLab.com, or for the instance on Self-Managed/Dedicated. GitLab Duo availability and beta/experimental settings may also be required depending on the deployment.

## OAuth caution

GitLab supports OAuth 2.0 Dynamic Client Registration for MCP. GitLab also documents reusing a pre-registered OAuth application with the `mcp` scope and a non-confidential client when the MCP client supports pre-configured OAuth credentials. The redirect URI must exactly match the MCP client’s redirect URI.

Do not treat Hermes’ generic OAuth flow as automatically least-privilege. In the reviewed connection attempt, Hermes generated a request containing broad unrelated scopes, including write, runner, registry, admin, sudo, and other capabilities. For a read-only request, stop before approval unless the displayed scopes have been reviewed and constrained. Prefer a provider-specific read-only credential or a pre-registered OAuth setup with explicitly limited scopes. The exact minimum GitLab scopes depend on which MCP tools are needed and must be validated against GitLab’s current documentation.

## Verification

After authentication, verify both:

```bash
hermes mcp list
hermes mcp test gitlab
```

Then exercise a harmless read-only GitLab operation. A saved server entry or an HTTP 401/403 response proves configuration or permission failure, not a working connection.

## Token versus MCP verification

A GitLab personal access token may authenticate successfully to REST endpoints such as `/api/v4/user` while the MCP endpoint remains unavailable or unsupported for that token. Treat REST-token success as a separate check; only a successful `hermes mcp test gitlab` with tool discovery and a harmless read-only call establishes MCP connectivity. When Hermes header auth is used, its interactive add flow stores the secret in Hermes’ `.env` (for example, `MCP_GITLAB_API_KEY`) and may save a disabled entry after failed discovery; inspect `hermes mcp list`, re-enable through `hermes config set mcp_servers.gitlab.enabled true` if needed, and retest after GitLab-side MCP access is enabled. Restart Hermes after successful configuration because discovery happens at startup.

## Security note

Never put GitLab tokens in chat, copied configuration examples, or shell history. Use Hermes’ interactive credential path or another local secret mechanism. This session did not complete a GitLab authentication, so no successful connection workflow should be inferred from it.
