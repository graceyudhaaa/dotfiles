# Google Workspace MCP: multiple Google accounts

Use a distinct Hermes MCP server name and a distinct `WORKSPACE_MCP_CREDENTIALS_DIR` for each Google account. The same Desktop OAuth client-secret JSON may be reused if the OAuth client is authorized for both accounts; never reuse the credential directory, because the server stores account tokens there.

Example for a second read-only account:

For least privilege, narrow the registered service set when only one service is needed (for example, add `--tools gmail` before the read-only flag). This prevents unrelated services from contributing scopes to the OAuth consent request.

```bash
mkdir -m 700 -p "$HOME/.google_workspace_mcp/personal-credentials"
hermes mcp add google-workspace-personal \
  --command uvx \
  --connect-timeout 30 \
  --env GOOGLE_CLIENT_SECRET_PATH=/secure/path/client_secret.json \
        WORKSPACE_MCP_CREDENTIALS_DIR="$HOME/.google_workspace_mcp/personal-credentials" \
  --args workspace-mcp --read-only
```

`--args` must be last. Review the discovered tools before accepting the enable prompt. Verify separately:

```bash
hermes mcp list
hermes mcp test google-workspace-personal
```

A successful handshake and tool discovery do not authenticate the Google account. Trigger a harmless account-specific read, passing the required `user_google_email`; complete the browser OAuth flow, then retry the read. The OAuth URL generated for one attempt contains state and PKCE values and should be used promptly; request a fresh URL if the attempt expires.

To reset only one account, remove and recreate only its named MCP server and clear only its credential directory. Do not touch the other account's directory:

```bash
hermes mcp remove google-workspace-personal
rm -rf "$HOME/.google_workspace_mcp/personal-credentials"
mkdir -m 700 "$HOME/.google_workspace_mcp/personal-credentials"
# re-run the add command above
```

After a reset, report the state as configured, handshake/tool discovery verified, and Google OAuth pending until an account-specific read succeeds. A new Hermes session is needed after configuration changes so the newly discovered tools are loaded.