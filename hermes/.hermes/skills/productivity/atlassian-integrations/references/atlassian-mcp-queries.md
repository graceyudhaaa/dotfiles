# Atlassian Rovo MCP — JQL & payload-handling recipes

Verified 2026-08 against the official remote server (`https://mcp.atlassian.com/v1/mcp/authv2`, OAuth).

## Finding the current user

`atlassianUserInfo` (no args) returns `account_id`, `email`, `name`. Example output:

```json
{"account_id": "712020:f603a521-...", "name": "Grace Yudha Satriawan",
 "email": "grace.yudha@admo.astra.co.id", ...}
```

Use `assignee = currentUser()` in JQL instead of hard-coding the account id.

## Reliable JQL patterns

Open issues assigned to me, newest first (checked for truncation):

```text
project = DWH AND assignee = currentUser() AND status not in (Done, Dropped) ORDER BY updated DESC
```

Single-issue lookup (verifying status/assignee before acting):

```text
key = DWH-6089
```

Tool parameters that matter:

- `searchResultMode: "issues"` — do not count; use `"count"` only when a trusted total is required.
- `fields`: start with `summary, status, priority, assignee, reporter, created, updated, issuetype, labels, project, components`. Omit `comment` and `description` unless needed — they dominate payload size.
- `responseContentFormat: "markdown"` — readable plain text for descriptions.

## Truncation: always check `isLast`

The response object has a top-level `isLast` boolean. When `isLast: false`, more pages exist (`nextPageToken`). Common cause: query without status filter hits `maxResults`. Narrow the JQL rather than paginating blindly.

## Spillover recovery (large results)

A 100-issue query (default fields) returned ~580 KB and was persisted by Hermes to
`~/.hermes/cache/spillover/call_<id>.txt` with a `<persisted-output>` result. Do NOT re-run the remote query — parse the file. Its shape is a double-encoded JSON string:

```text
{"result": "{\n  \"issues\": [...],\n  \"isLast\": true\n}"}
```

Parse recipe (python3):

```python
import json
raw = open(path, encoding='utf-8').read()
outer = json.loads(raw)          # -> {"result": "<json string>"}
data = json.loads(outer['result'])  # -> real API payload
issues = data['issues']
# fields.*: status.name, assignee.displayName, priority.name, updated, ...
```

Write the parser to a temp file first; one-liners with `python3 -c` break on the escaped quotes inside the double-encoded JSON.

## Known MCP surface gaps

- No board/column or sprint mapping tools — kanban columns must be derived from issue `status` names, and that derivation stated to the user.
- `fetch` requires an ARI; use the JQL search tool for plain issue keys.

## Site context

- Site: https://astradigitalmobil.atlassian.net (ADMO, project "Data" = DWH, board mirrors statuses incl. Dropped/Review)
- cloudId: `310d0a8c-2a75-4afe-9563-2467bb27ce17` (also embedded per-result in `search` output as `metadata.cloudId`)
