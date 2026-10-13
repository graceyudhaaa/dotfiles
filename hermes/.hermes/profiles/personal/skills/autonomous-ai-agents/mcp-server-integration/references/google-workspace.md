# Google Workspace read-only MCP notes

## Implementation used in the reviewed session

No Google-owned remote MCP endpoint was established during the review. The working implementation was the open-source `workspace-mcp` package from `taylorwilsdon/google_workspace_mcp`, installed on demand with `uvx`. Treat it as a third-party server and review/verify its source and release before using it in a higher-trust environment.

The server supports a provider-enforced read-only mode:

```text
uvx workspace-mcp --read-only
```

Its CLI documents that `--read-only` requests only read-only Google scopes and disables tools requiring write permissions. It supports Gmail, Drive, Calendar, Docs, Sheets, Slides, Forms, Tasks, Contacts, Chat, Custom Search, and Apps Script. In the reviewed setup, discovery returned 59 read-only tools.

## Hermes setup recipe

Inspect first:

```bash
hermes mcp list
hermes mcp add --help
```

Add as a local stdio server. Hermes' `--args` option consumes the rest of the command line, so it must be last. If using a client-secrets JSON file, pass its path as an explicit child-process environment variable; this avoids copying the client secret into Hermes YAML:

```bash
chmod 600 /path/to/client_secret.json
hermes mcp add google-workspace \
  --command uvx \
  --connect-timeout 30 \
  --env GOOGLE_CLIENT_SECRET_PATH=/path/to/client_secret.json \
  --args workspace-mcp --read-only
```

The command performs discovery and asks whether to enable the discovered tools. Review the list; do not blindly enable tools from an untrusted server. Verify configuration and discovery separately:

```bash
hermes mcp list
hermes mcp test google-workspace
```

A successful stdio handshake and tool discovery do not prove that a Google account is authenticated. Report these states separately: configured, server handshake succeeded, tools discovered, Google OAuth completed, and a harmless read-only call verified.

## Credentials

The server source supports these credential mechanisms:

- `GOOGLE_OAUTH_CLIENT_ID` and `GOOGLE_OAUTH_CLIENT_SECRET` environment variables;
- `GOOGLE_CLIENT_SECRET_PATH` or `GOOGLE_CLIENT_SECRETS` for a client-secrets file;
- a credential directory selected by `WORKSPACE_MCP_CREDENTIALS_DIR`, falling back to `GOOGLE_MCP_CREDENTIALS_DIR`, then `~/.google_workspace_mcp/credentials`.

Keep client secrets in Hermes' `.env` or another supported secure secret mechanism, not in chat, shell history, or YAML literals. If config needs to pass a secret to a stdio subprocess, use an environment placeholder such as `${GOOGLE_OAUTH_CLIENT_ID}` and `${GOOGLE_OAUTH_CLIENT_SECRET}`; Hermes resolves placeholders from the active `.env` when loading MCP configuration. Never print the resolved values.

For a user who has no OAuth client yet, direct them to Google Cloud Console to create a Desktop OAuth client, enable only the APIs needed by the selected services, configure the consent screen/test user, and download the JSON. Ask for the local path to the JSON, not its contents. Advanced Protection may require Workspace-admin allowlisting of the OAuth client.

## OAuth callback and authenticated smoke tests

The server exposes a legacy `start_google_auth` tool for local OAuth. It requires both `service_name` (for example, `gmail`) and `user_google_email`; without the email it returns a validation error. The tool opens or returns a Google authorization URL and uses a localhost callback. When driving the server manually over stdio, keep the server process alive until the browser callback completes; terminating a short-lived probe immediately after receiving the URL can kill the callback listener. In a normal Hermes session, let the running MCP connection handle the callback and then retry the original read.

`hermes mcp test` reports stdio discovery, often as `Auth: none`; this is expected for a subprocess and is not proof of Google OAuth. After authorization, make a harmless provider call. For Gmail, the read-only smoke-test sequence is:

```text
search_gmail_messages(
  query="in:anywhere",
  user_google_email="user@example.com",
  page_size=1,
  include_headers=true,
)
get_gmail_message_content(
  message_id="<id from the search>",
  user_google_email="user@example.com",
)
```

Use the returned newest message only after confirming the search result is ordered newest-first. If the server reaches Google but reports `X API is not enabled for your project`, authentication is working and the missing prerequisite is provider-side. Enable the specific API using the link from the error, wait for propagation, and retry; do not misclassify this as an OAuth failure.

## Operational pitfalls

- Do not call the transport itself "read-only" merely because it is stdio or HTTP; the provider's flags and OAuth scopes enforce the boundary.
- Do not report authentication success just because `hermes mcp add` or `hermes mcp test` discovers tools.
- Configuration changes require starting a new Hermes session before the agent can use newly discovered MCP tools.
- If the user selects all Workspace services, expect extra Google APIs and possibly service-specific prerequisites (for example, Chat or Apps Script). Prefer a narrower `--tools` or service selection when the user's need is narrower.
