# GitLab merge-request review reference

Use this reference for a read-only explanation or review of a GitLab merge request after the GitLab MCP server has been connected.

## Review data to collect

Collect these before making a readiness claim:

- MR metadata: title, author, state, draft status, source/target branches, description, head SHA, labels, and web URL.
- Merge state: `merge_status`, `detailed_merge_status`, `has_conflicts`, and `blocking_discussions_resolved`.
- Complete changed-file list and diff, including all commits rather than only the latest commit.
- General notes, inline discussions, `resolvable`, and `resolved` flags.
- Approval state and required approvals.
- MR pipelines and their jobs, including `status`, `when`, `started_at`, `finished_at`, and `allow_failure`.

## Read-only REST fallback

If the MCP tool is unavailable or does not expose a needed field, use the GitLab REST API without mutating operations. URL-encode the project path and pass the token through the process environment; never print it:

```bash
PROJECT='olxautos-id/panamera/datascience/ds-models/gandalf-sagemaker'
ENCODED_PROJECT='olxautos-id%2Fpanamera%2Fdatascience%2Fds-models%2Fgandalf-sagemaker'
BASE="https://gitlab.com/api/v4/projects/${ENCODED_PROJECT}"

curl -fsSL -H "PRIVATE-TOKEN: ${GITLAB_MCP_TOKEN}" "$BASE/merge_requests/97"
curl -fsSL -H "PRIVATE-TOKEN: ${GITLAB_MCP_TOKEN}" "$BASE/merge_requests/97/changes"
curl -fsSL -H "PRIVATE-TOKEN: ${GITLAB_MCP_TOKEN}" "$BASE/merge_requests/97/notes?per_page=100&sort=asc"
curl -fsSL -H "PRIVATE-TOKEN: ${GITLAB_MCP_TOKEN}" "$BASE/merge_requests/97/approvals"
curl -fsSL -H "PRIVATE-TOKEN: ${GITLAB_MCP_TOKEN}" "$BASE/merge_requests/97/pipelines?per_page=100"
curl -fsSL -H "PRIVATE-TOKEN: ${GITLAB_MCP_TOKEN}" "$BASE/pipelines/PIPELINE_ID/jobs?per_page=100"
```

The IID in the example is illustrative; substitute the requested MR IID. Filter JSON locally before printing so descriptions, diffs, and notes do not overwhelm the review context.

## Interpreting GitLab state

- `merge_status: can_be_merged` means GitLab sees no merge conflict that prevents merging; it does not mean the review is ready.
- `detailed_merge_status: discussions_not_resolved` or `blocking_discussions_resolved: false` means unresolved blocking discussions remain.
- `has_conflicts: false` only rules out a conflict; it does not clear security, approval, test, or policy gates.
- Jobs with `status: manual`, no `started_at`, and no `finished_at` have not run. Treat them as unverified, even when the MR description claims local tests passed.
- A green optional job with `allow_failure: true` is not equivalent to a required passing gate.

## Security findings

For dependency/security comments, summarize each unique finding as:

```text
package, installed version, CVE or rule, severity, fixed version, file/line, unresolved/resolved state, impact, recommended remediation
```

Separate scanner-reported findings from independently confirmed exploitability. A dependency scanner finding is sufficient to explain a blocked security gate, but do not claim the application is exploitable without evidence that the vulnerable code path is reachable in this service.

## Final report shape

1. One-sentence verdict: ready, needs changes, or unverified.
2. What the MR changes.
3. Blocking problems, ordered by severity, with file/line references.
4. CI and security verification state, separating test/lint/type-check results.
5. Non-blocking risks and open questions.
6. Minimal next actions.

Do not approve, merge, resolve discussions, or post review comments unless explicitly requested. Never expose tokens, private headers, or unrelated private project data.
