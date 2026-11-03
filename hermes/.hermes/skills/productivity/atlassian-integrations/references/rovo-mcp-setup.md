# Atlassian Rovo MCP setup notes

## Verified official endpoint

Atlassian's official setup guide identifies this OAuth-capable remote MCP endpoint:

```text
https://mcp.atlassian.com/v1/mcp/authv2
```

The guide says it supports MCP-compatible clients, starts an Atlassian authentication flow, and operates within the signed-in user's existing access controls and permissions. Atlassian's product page describes the server as connecting Jira and Confluence to external AI assistants through OAuth.

Sources:

- https://support.atlassian.com/rovo/docs/getting-started-with-the-atlassian-remote-mcp-server/
- https://www.atlassian.com/platform/rovo-mcp

## Verified Hermes command surface

The Hermes CLI help exposed the following supported command shape:

```bash
hermes mcp add NAME --url URL --auth {oauth,header}
hermes mcp list
hermes mcp test NAME
hermes mcp configure NAME
```

The tested Jira Cloud setup is:

```bash
hermes mcp add atlassian \
  --url https://mcp.atlassian.com/v1/mcp/authv2 \
  --auth oauth
```

Hermes discovers MCP tools at startup, so restart the agent after adding or removing a server. `hermes mcp configure atlassian` is the supported way to reduce the discovered tool set after authentication and discovery.

## Catalog check before direct configuration

Run:

```bash
hermes mcp catalog
```

A local catalog snapshot may not contain a Jira/Atlassian preset even though direct remote MCP configuration works. Treat catalog output as runtime state, not as a permanent product capability claim. If a preset is present in a future version, inspect its manifest and prefer the approved preset when it matches the deployment.

## Security and compliance notes

- OAuth is preferred over manually managing a Jira token for the official remote server.
- Atlassian states that actions are performed within the signed-in user's permissions.
- Atlassian's public product page states that the service does not store or cache Jira or Confluence content, but organization policy and compliance requirements still need to be checked.
- The product page currently notes that Atlassian Cloud customers have access subject to site-level rate limits and that the service does not currently support FedRAMP or HIPAA requirements. Re-check the official page before relying on those details for a deployment decision.
- Jira Data Center/server should be treated as a separate integration case; validate the organization's approved self-hosted REST/MCP path instead of assuming the Cloud endpoint can reach it.

## Verification sequence

1. Add the server with `--auth oauth`.
2. Restart Hermes.
3. Complete the browser OAuth flow using the intended Atlassian account.
4. Run `hermes mcp list`.
5. Run `hermes mcp test atlassian`.
6. Start a fresh Hermes session and confirm that Atlassian tools were discovered.
7. Exercise a read-only query against a known issue before enabling mutation tools.
