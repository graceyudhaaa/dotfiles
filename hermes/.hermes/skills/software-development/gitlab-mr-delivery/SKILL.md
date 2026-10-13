---
name: gitlab-mr-delivery
description: "Use when delivering GitLab changes through a verified MR."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos]
metadata:
  hermes:
    tags: [gitlab, merge-request, git, delivery, verification]
---

# GitLab Branch-to-MR Delivery

Use this workflow when the user asks to push implemented repository changes and create a GitLab merge request. The deliverable is not merely a pushed branch: it is a verified commit, a remote branch, and a confirmed MR URL—or an explicit report that MR creation could not be verified.

## Workflow

1. Inspect before mutating:
   - `git status --short --branch`
   - `git remote -v`
   - current branch and upstream
   - `.gitignore` and untracked local artifacts such as `.hermes/`
   - fetched `origin/develop` and the remote source-branch SHA; do not rely on a stale local tracking ref
   - establish the merge base (`git merge-base origin/develop HEAD`) and inspect both commit ancestry (`git log --left-right --oneline origin/develop...HEAD`) and the resulting tree diff; branch names and merge-commit titles alone do not prove the current tip's commits are merged
   - inspect existing remote branches for the same issue/feature before choosing a source branch. For a candidate, compare `git merge-base <requested-target> origin/<candidate>`, its parent commit, ancestry, and tree diff. A matching ticket/slug does not prove that the branch is based on the requested target. Do not rewrite or extend a same-issue branch based on a different target merely to satisfy naming or avoid a duplicate; create a distinct ticket-prefixed branch from the requested target, preserve the intended changes, and check for an existing MR when possible.
   Preserve user-local plans and session artifacts; add a narrowly scoped ignore rule rather than deleting them.
   If the user only reports a merge conflict or shares an MR URL without asking for a change, treat that as authorization to diagnose, not to mutate or push. Inspect the MR source/target, current source SHA, fetched target, explicit conflict paths, and auto-merged files for regressions; summarize the findings and ask whether they want the source branch updated before writing or pushing. After authorization, when a history rewrite was not requested, prefer merging the fetched target into a local branch at the verified MR source SHA (`git merge --no-commit --no-ff <target>`), resolve conflicts while retaining target-only fixes and intended feature behavior, validate, commit, and fast-forward-push to the existing source branch. Do not force-push for an ordinary conflict resolution. Read back both the remote source ref and `refs/merge-requests/<iid>/head`; if GitLab's merge ref/status is unavailable, report the source update as verified but the live conflict indicator as unverified.

2. Run the repository's relevant tests, lint, type, compile, and lock checks before delivery. For a Pipenv-to-uv or Python-runtime migration, use the target runtime with `uv run --locked pytest`, `uv lock --check`, `uv run --locked ruff check`, and compileall; do not treat a legacy virtualenv failure as a migration failure when it uses the pre-migration interpreter. Report tests separately from Ruff/ty and distinguish unavailable tools from passed checks.
3. Review the staged diff and run a security scan for added secrets, shell injection, dangerous eval/exec, unsafe deserialization, and SQL interpolation. Use an independent reviewer when the change is substantive.

   Delegated reviews may complete asynchronously after the first push or MR creation. Treat a returned review as an active follow-up: check whether its findings apply to the current remote tip, reproduce blocking findings with focused tests, and fix them on the same open MR branch when appropriate. Re-run relevant tests/lint, commit and push the correction, then read back the remote SHA. Treat non-blocking suggestions as explicit tradeoffs rather than silently presenting them as addressed. If a reviewer says tests were unavailable but direct test output exists, trust the verified command output and state that discrepancy accurately.
4. Commit with a descriptive message. If the commit is already verified and not pushed, amend only when the requested delivery cleanup belongs in the same change; otherwise use a separate commit.
5. Validate the source branch name against the repository's remote-hook convention before pushing; do not assume a locally valid name is accepted remotely. If the hook requires a ticket prefix/case (for example `HOTFIX-<number>`), rename locally before the first push. Push the exact feature branch to `origin`. Confirm the remote ref and commit with `git ls-remote` or an equivalent read-back.
6. Create the MR targeting the requested branch, usually `develop`, using authenticated `glab`, GitLab API, or GitLab SSH push options. Keep title and description concise and include verification evidence. For a stacked MR, preserve the existing feature branch's commits and set the target explicitly; do not push directly to the target branch. When an existing MR branch receives a verified merge/integration commit, fast-forward-push that branch and re-read the remote ref so the MR contains the integrated result.
7. When splitting an existing MR into stacked MRs, first classify commits into a base layer and dependent layer. Keep the original source branch at the base commit and force-update it only with `--force-with-lease` against the exact observed remote SHA. Create a new dependent branch at the previous full tip and target it at the base branch. For a focused post-merge fix, restore the dependent branch to its pre-fix SHA, create a new fix branch containing only the fix commit, and target the dependent branch. If the remote source branch has been force-rewritten to the target branch after merge, do not push a fix to it; fetch refs, branch from the actual `origin/develop`, and create a new fix branch/MR.

   A branch may retain or reuse the name of a previously merged MR while its current tip contains newer, unmerged commits. Determine the merge base and classify every intended commit not represented by the requested target; do not infer this from branch names or merge-commit titles. If reusing the branch would update an already merged/closed MR, create a fresh branch from the latest target and cherry-pick all intended unmerged commits in order—not merely the newest feature/fix commit. Include older outstanding branch commits when the target tree lacks their changes, then compare the resulting tree diff and rerun validations. For a true single post-merge fix, carry only that fix commit. If the requested target is protected, direct `git push HEAD:develop` is expected to fail; an MR is the required delivery path.

   For a multi-layer stack, preserve the original full tip as the top child branch before rewriting the existing source branch. Create each layer branch at its intended commit boundary, then explicitly set each child MR target to the previous layer branch. Force-update only the existing base branch, using the exact observed remote SHA in `--force-with-lease`; push the intended base commit explicitly, not the still-full local branch by accident. Push children in dependency order and use MR creation push options only on real branch updates.

   When recovering a stack whose MRs were merged into parent branches but not into the intended target, do not infer the complete branch from MR number, branch name, or merge order. Fetch the current target and every surviving stack branch/MR head. Inspect `git log --graph --decorate --oneline --all`, commits unique to each candidate (`git log <target>..<candidate>`), and both the merge-base diff (`git diff <target>...<candidate>`) and tip-tree diff (`git diff <target> <candidate>`). Choose only a candidate whose unique commits and tree contain every intended missing layer; a newer parent branch can still contain only an earlier layer. Simulate integration against the fetched target with `git merge-tree --write-tree <target> <candidate>` and inspect `CONFLICT` output even when the command exits zero. Check the proposed tree for regressions to target-only fixes (for example, CI image versions or build flags). If the candidate conflicts or reverts target fixes, do not recommend a direct merge: integrate from the current target, resolve conflicts while preserving target fixes and stack behavior, then verify the final diff and MR target.

   After a stack rewrite, map review feedback to the current MR that owns the affected files. Inspect branch ancestry, current MR source/target, and changed paths before editing. If the cited MR number no longer matches that layer, apply the change to the owning branch and state the mismatch; do not put the change on a different layer solely because feedback names an older MR. Verify the resulting remote SHA and concrete MR URL.

   Verify every remote branch SHA after push. Read `refs/merge-requests/<iid>/head` for each MR source and, when available, inspect `refs/merge-requests/<iid>/merge` parents/subject to verify the target chain. GitLab's synthetic `/merge` ref may lag after a force-push while `/head` already reflects the new source; treat the source head as authoritative, retry the merge-ref read later, and report stale merge metadata or pipeline state as unverified until it refreshes. Do not infer a current MR source SHA from an old merge ref.
8. Verify the MR by reading back its URL/ID through the same authenticated interface. A no-op push can report `Everything up-to-date` without creating or identifying an MR; if using SSH push options, ensure a real ref update occurs or use an authenticated API/CLI. Do not claim an MR was created from a generic `/-/merge_requests/new` form URL or from a push message unless the returned data identifies the actual MR. An unauthenticated API 404 for a private project is access-limited evidence, not proof that the MR is absent. If GitLab's push response supplies a concrete MR URL/IID but authenticated metadata read-back is unavailable, report the URL/IID as server-reported, verify the pushed source ref SHA, and explicitly label MR metadata/state as unverified.
9. Treat delivery states as distinct and report them precisely: pushed branch, MR created, merge requested/merge-when-pipeline-succeeds enabled, and merged into the target are separate facts. Verify an actual merge by reading the target branch SHA and/or the MR state and merged commit through GitLab API/CLI. A successful SSH push-option response plus an MR URL proves neither that auto-merge was enabled nor that the MR has merged; if the authenticated read-back path is unavailable, say the merge is unverified/pending rather than claiming completion.
10. For pipeline/configuration fixes, compare the deployed target's live pipeline definition or execution metadata with the local generated configuration before delivery. A locally fixed config does not affect an already registered pipeline until the pipeline update job/upsert runs; capture the old live value and verify the new live value after deployment when permissions allow.

## Evidence gathering for completed runtime-upgrade work

When the user asks for links proving that a runtime upgrade was deployed, treat this as an evidence-collection task rather than an MR-creation task. Identify the canonical Jira/task key and search its comments or activity for GitLab MR references, merge commits, deployment jobs, health checks, and live API checks. Prefer URLs copied from authoritative task activity or verified Git history; do not infer an MR IID from a branch name.

Separate evidence into distinct claims:

- source change: the MR and the exact merge commit;
- deployment execution: the downstream deployment job URL and environment;
- runtime behavior: health/API verification with timestamp and HTTP result;
- observability: a Datadog service/log/APM/deployment-tracking view.

A Datadog dashboard URL constructed from a known service/environment is a useful filtered view, but it is not proof that a deployment event or trace was found. Label it as a filtered view unless Datadog data was actually read back. Never claim a Datadog deployment event, trace, log, or service version was verified from repository, Jira, or GitLab evidence alone. If the Datadog API/UI cannot be queried, provide the filtered link and explicitly state the verification boundary.

For Python/runtime migrations, also record the deployed image/runtime evidence when available (for example, the CI build command or image tag containing `python:3.13`) and distinguish STG from production. A successful health check proves availability, not complete functional or production rollout; retain the exact endpoint, timestamp, status, and deployment job link.

For a compact reusable evidence checklist and URL patterns, see `references/runtime-upgrade-evidence.md`.

## Commit grouping and history rewrites

- Before committing, inspect the complete diff and group independent concerns into focused commits. Keep each concern's implementation, regression tests, and relevant documentation together; order commits by dependency. Do not default to one omnibus commit when the branch contains separable HTTP, rendering, worker, or CI changes.
- When the user says to stop testing, do not run more tests. Report the last verified result and clearly mark any later changes that were not re-tested.
- Splitting a commit after it has been pushed rewrites remote history. Get explicit user approval first. Read the exact current remote SHA, rewrite locally, then push with an exact `--force-with-lease=<ref>:<observed-sha>`; stop if the remote moved. Read back the remote ref and compare it with the new local `HEAD`.

## Failure handling

- Before choosing an auth fallback, check whether a GitLab MCP integration is available and follow its documented authentication path. If `GITLAB_MCP_TOKEN` is configured for MCP, do not assume it is a raw GitLab REST personal access token; use it through the authenticated MCP integration or validate REST scope with a read-only request. Never print the token.
- If `glab` is absent, check for an existing GitLab API token without printing it.
- If no API token is available, try SSH push options only when the server supports them.
- If the push succeeds but MR creation cannot be verified, report the pushed branch and provide the prefilled MR creation URL as a fallback, explicitly labeling it as not-yet-created.
- If SSH push-option MR creation is attempted after the branch is already current, add a meaningful verified follow-up commit when one is genuinely needed, then push that update with the options; avoid empty metadata-only commits.
- Never fabricate an MR URL, approval state, pipeline result, merge request state, or target branch.
- Do not call a merge-when-pipeline-succeeds request an immediate merge; verify the target branch after the pipeline or explicitly report it as pending.
- Do not push directly to `develop` unless the user explicitly requests that; use a feature branch and MR by default.

## Repository hygiene

Keep `.hermes/` plans and local runtime artifacts out of the commit unless the user explicitly asks to publish them. After delivery, verify `git status` and report any remaining untracked or ignored state.

For exact GitLab API fields, SSH push-option examples, and verification commands, see `references/gitlab-mr-delivery.md`. For interpreting a concrete MR URL returned by `git push` when API read-back is unavailable, see `references/push-response-mr-verification.md`.
