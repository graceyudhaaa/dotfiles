# Creating GitLab MRs via REST API (no glab, no GitLab MCP)

Verified recipe for the user's environment (2026-08): `glab` is NOT installed
and no GitLab MCP server is registered in the tool catalog, but a personal
access token is available in the shell as `GITLAB_MCP_TOKEN` (memory note:
"GitLab MRs gated by Orca; API via GITLAB_MCP_TOKEN env"). Never print token
values.

## Steps

```bash
# Project path URL-encoded (slashes -> %2F)
PROJ="olxautos-id%2Fpanamera%2Fdatascience%2Fds-models%2Ffrodo"
HDR="PRIVATE-TOKEN: ${GITLAB_MCP_TOKEN}"

# 1. Confirm identity and that no MR already exists for the branch
curl -s --header "$HDR" "https://gitlab.com/api/v4/user"
curl -s --header "$HDR" \
  "https://gitlab.com/api/v4/projects/$PROJ/merge_requests?source_branch=<branch>&state=all"

# 2. Create — write the JSON payload to a temp file first (avoids shell
#    quoting hazards), then POST
curl -s --request POST --header "$HDR" --header "Content-Type: application/json" \
  --data @/tmp/mr_payload.json \
  "https://gitlab.com/api/v4/projects/$PROJ/merge_requests"

# 3. VERIFY the MR exists (external state verification): fetch by iid and
#    confirm state=opened, source->target, web_url, and that sha == local HEAD
curl -s --header "$HDR" "https://gitlab.com/api/v4/projects/$PROJ/merge_requests/<iid>"
```

## Payload essentials

```json
{
  "source_branch": "<branch>",
  "target_branch": "develop",
  "title": "<TICKET>: <summary>",
  "description": "## Summary ... ## Changes ... ## Key design notes ... ## Test plan ... \n\nCloses <TICKET>",
  "remove_source_branch": true
}
```

MR description conventions that worked: per-file change list, key design
notes/decisions, a manual test plan with deployment prerequisites called out
explicitly (image rebuild, IAM grants), and `Closes <TICKET>` at the end.

## Pitfalls

- Check for an existing MR from the same source branch BEFORE creating
  (duplicate MRs pollute the board).
- Verify `sha` of the created MR equals local HEAD before telling the user
  "it's up" — a branch that isn't fully pushed creates an MR from stale code.
- Always read back the MR after creation (GET by iid); a 200 on POST is not
  proof the MR is visible in the expected state.
- Clean up the temp payload file afterwards.
