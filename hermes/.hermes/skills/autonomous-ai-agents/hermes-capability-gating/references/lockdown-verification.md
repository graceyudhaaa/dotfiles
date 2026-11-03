# Lockdown Verification

This reference records the verified pattern for the active default profile.

## Commands

Disable ordinary toolsets:

```bash
hermes tools disable web browser terminal file code_execution vision skills todo memory session_search clarify delegation cronjob
```

Disable configured MCP servers:

```bash
hermes config set mcp_servers.<server-name>.enabled false
```

Apply hard suppression to every known toolset. Generate the list from the installed Hermes source rather than maintaining a stale hand-written list:

```bash
TOOLSETS=$(PYTHONPATH="$HOME/.hermes/hermes-agent" python3 -c 'import json; from toolsets import TOOLSETS; print(json.dumps(sorted(TOOLSETS.keys())))')
hermes config set agent.disabled_toolsets "$TOOLSETS"
```

Stop bundled skill seeding and disable installed skills:

```bash
hermes skills opt-out
hermes config set skills.disabled '<JSON array of installed skill directory names>'
```

## Verification checklist

- `hermes config get agent.disabled_toolsets` contains every known toolset, including `terminal`, `file`, `skills`, `clarify`, and `kanban`.
- `hermes skills list --enabled-only` shows zero enabled skills.
- `hermes config get mcp_servers` shows `enabled: false` for every configured server.
- `/reset` or a new Hermes process is used before judging the runtime tool surface, because tool changes are not applied mid-conversation.

The configuration changes are profile-local. Existing skill files and MCP definitions remain on disk unless deletion is explicitly requested.
