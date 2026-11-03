---
name: git-rebase-integration
description: Rebase branches and resolve Git conflicts safely.
version: 0.1.0
author: Grace Yudha, Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [git, rebase, conflicts, integration, verification]
    related_skills: [requesting-code-review]
---

# Git Rebase Integration Skill

Use this skill when a user asks to rebase or merge the current feature branch with a remote branch, especially when the branches contain overlapping pipeline, configuration, lockfile, inference, or test changes. The goal is a completed, semantically verified integration—not merely starting the command. Preserve the user’s uncommitted work and resolve conflicts according to the intended combined behavior. Do not push for a generic rebase request; an explicit request to fix a conflict in an existing hosted MR ordinarily authorizes updating that MR’s source branch unless the user specifies local-only work. Use an exact `--force-with-lease` when the update rewrites history, and verify the MR source ref afterward.

## When to Use

- A user asks to rebase or merge the current branch with `origin/<branch>` or another named ref.
- A rebase or merge stops on conflicts, or completes but the correct result requires combining both sides’ behavior.
- A rewritten or merge-integrated branch needs post-operation history, semantic, cleanliness, and syntax verification.

Don't use for:

- A merge request review without a requested history rewrite; use `requesting-code-review`.
- Automatically pushing a rebased branch or force-updating a remote without explicit authorization.
- Discarding local work just to make a rebase complete.

## Prerequisites

- Work in the existing repository checkout and preserve its current branch unless the user names another checkout or branch.
- Confirm the repository, current branch, worktree state, and configured remotes with `terminal`.
- Fetch the exact target ref before rebasing. Do not assume a stale local remote-tracking ref is current.
- If the worktree is dirty, stop and report it unless the user explicitly authorizes a stash/commit strategy. Do not include unrelated files in conflict resolution.

## Quick Reference

```text
git status --short --branch
git remote -v
git fetch origin <target-branch>
git rebase origin/<target-branch>
git status --short
git diff --check origin/<target-branch>..HEAD
git log --oneline --decorate --graph
```

## Procedure

1. Identify the repository and current branch. Run `git status --short --branch`, `git remote -v`, and `git branch --show-current`. Completion criterion: the checkout and branch match the request, and any worktree changes are accounted for.
2. Fetch the exact target branch: `git fetch origin <target-branch>`. Completion criterion: fetch output confirms the requested branch was retrieved.
3. Choose the integration operation explicitly. Use `git rebase origin/<target-branch>` when linear history is required; use `git merge --no-commit --no-ff origin/<target-branch>` when preserving both parent histories is preferred. Completion criterion: Git reports success, or the active conflict set is listed precisely.
4. If conflicts occur, inspect each unmerged file with `git status`, `git diff --name-only --diff-filter=U`, and focused `git diff --cc`. For a completed merge, also inspect both-parent semantics with `git diff --stat HEAD^1 HEAD` and `git diff --stat HEAD^2 HEAD`; a clean merge can still select the wrong side for overlapping files. Read the target-side file, the feature-side file, and the relevant commit summaries where intent is unclear. Completion criterion: every conflict or automatic side-selection has an explicit semantic decision.
5. Resolve conflicts by combining compatible behavior, not by blindly choosing `ours` or `theirs`. For pipeline definitions, retain required upstream inputs/outputs and add new processing steps only when their dependencies and ordering are valid. For configuration and lockfiles, preserve the union of independently required entries and avoid duplicate or malformed records. Completion criterion: no conflict markers remain and each resolved file parses.
6. Stage only the intended resolved files with `git add`. Continue using `GIT_EDITOR=true git rebase --continue` when a noninteractive environment would otherwise block on the commit message. Completion criterion: Git advances to the next commit or reports a new, actionable conflict.
7. Repeat inspection and resolution until Git reports the rebase or merge completed successfully. Never skip a commit merely to bypass a conflict unless the commit is demonstrably already represented and the user’s requested behavior remains intact. For a merge, commit only after inspecting the resulting tree against both parents; if the result unexpectedly matches the wrong parent, abort/amend and restore the intended feature behavior before reporting completion.
8. Verify the result with `git status --short --branch`, `git diff --check origin/<target-branch>..HEAD` (or the appropriate parent diff for a merge), a conflict-marker search, and `git log --oneline --decorate --graph`. Completion criterion: the worktree is clean, no conflict markers remain, the target is an ancestor of `HEAD`, and critical behavior is present in the resulting files—not merely in one parent.
9. Run the narrowest relevant syntax or focused test check available. Report unavailable test tooling honestly; a successful compile check is not a substitute for missing tests. Completion criterion: verification results are reported separately from the rebase/merge result.
10. If the user explicitly requests a push, push the exact verified ref and verify the remote ref resolves to the expected `HEAD`. If the user requests an MR, prefer the provider CLI/API after pushing; GitLab push options reject multiline descriptions, so use the API for a rich description. Read the MR back and verify source branch, target branch, title, state, and URL. Do not claim the remote or MR changed without this read-back.
11. Report the new `HEAD`, target ref, conflict-resolution decisions, verification results, remote ref, and MR URL when applicable.

## Conflict-Resolution Heuristics

- Treat the target branch as the new base and replayed commits as the requested feature history; preserve both sides when they represent distinct functionality.
- Resolve the feature’s intended behavior, not only the textual conflict: when disabling a subsystem, inspect and remove its initialization/construction and stale commented-out call sites as well as the write operation. Preserve separate channels (for example, operational application logs) when they are outside the requested scope.
- Update focused tests to assert the intended effect is absent. When removing a dependency/import, search for stale test patches against the old module path and update them; then run the focused test and report unrelated full-suite failures separately.
- A formatting-only conflict can be normalized while retaining all semantic additions.
- In a pipeline conflict, inspect the full step graph. A new step may need to coexist with an existing step rather than replace it; verify inputs, outputs, and step ordering.
- In `.gitignore`, preserve repository-wide ignores and add narrowly scoped negations needed to track fixtures or generated artifacts.
- In `uv.lock` or another lockfile, resolve the package entry as data: retain dependencies required by either valid project change, then let the project’s lock tooling regenerate if the conflict is broader than a single entry.
- Do not stage unrelated untracked files. An ignored or pre-existing local directory is not evidence that it belongs in the rebase.

## Pitfalls

- A clean initial status does not mean the rebase will be conflict-free; later replayed commits can conflict after earlier commits apply.
- `ours` and `theirs` semantics during rebase are easy to misread: inspect the actual conflict sides and commit intent before choosing.
- A successful `git rebase --continue` does not prove the final branch is correct; later commits may still conflict.
- A merge can report no textual conflicts while producing a tree that favors one parent across overlapping files. Compare the merge result to both parents and inspect critical behavior (for example, normalization functions and inference wiring) before committing the merge.
- The original branch’s upstream tracking ref may show `ahead/behind` after rebase or merge. That is expected until the integrated history is explicitly pushed, usually with an appropriate force-with-lease policy for rebases.
- GitLab push options cannot carry newline characters in MR descriptions; use the GitLab API for multiline descriptions and verify the created MR by reading it back.
- Do not report tests as passed when the test runner is unavailable. Run an independent syntax check if possible and label its scope.

## Verification

A rebase is complete only when all of these are true:

- `git status --short` has no unintended changes.
- `git diff --check origin/<target-branch>..HEAD` returns cleanly.
- No `<<<<<<<`, `=======`, or `>>>>>>>` conflict markers remain in tracked source/configuration files.
- `git merge-base --is-ancestor origin/<target-branch> HEAD` succeeds.
- For a GitLab MR, verify both the source branch and `refs/merge-requests/<iid>/head` resolve to the pushed SHA. After a history rewrite, refresh the local MR ref with a forced refspec (for example, `+refs/merge-requests/<iid>/head:refs/remotes/origin/mr/<iid>`), then compare the fresh target and fetched MR head with `git merge-tree --write-tree`. Inspect output for `CONFLICT`; some Git versions can return exit status zero while reporting textual conflicts.
- The relevant compile/test command has been run, with missing tooling reported rather than inferred away.
- The final response states the exact new `HEAD` and confirms whether any push occurred.

See `references/rebase-conflict-patterns.md` for a concise example of resolving overlapping pipeline, ignore-file, and lockfile changes.
