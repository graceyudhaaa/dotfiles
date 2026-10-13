# Local GitLab MR Metadata Fallback

Use this when GitLab MCP is configured but unavailable and the repository is already checked out locally.

## Procedure

1. Run `git status --short --branch` first. Preserve and report unrelated modified or untracked files; do not reset, clean, stash, or stage them without explicit scope.
2. Confirm the MR source branch and target branch. Compare the complete branch with `git diff <target>...HEAD`; a plain `git diff` only shows working-tree edits.
3. Review `git diff --stat`, commit subjects, and high-signal files: CI, Dockerfiles, dependency manifests and lockfiles, README, runtime configuration, entrypoints, and tests.
4. Draft paste-ready Markdown with a concise title and sections such as Summary, Changes, Validation, and Notes.
5. Distinguish tests added from tests actually executed. Do not claim CI, image builds, deployments, live-service validation, or remote MR edits unless directly observed.

A bot-protected GitLab web page does not make the local branch unusable. The final response should state that the result was derived locally and that no remote state was changed.

## Example evidence pattern

- Branch status: source branch and unrelated working-tree files.
- Scope: `git diff --stat <target>...HEAD` and commit range.
- Content: CI/Docker/dependency/runtime/test changes summarized from actual diffs.
- Validation: commands documented or run, clearly labeled separately.
- Remote state: explicitly unverified unless MCP/API read-back succeeds.
