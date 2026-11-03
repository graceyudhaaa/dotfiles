---
name: repository-state-transfer
description: "Use when transferring tracked setup between Git worktrees."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [git, worktrees, repositories, dotfiles, configuration, migration, secrets]
---

# Repository State Transfer

Use this skill when moving a tracked directory, configuration package, or setup from one Git worktree/repository into another. The goal is a focused, auditable transfer that preserves unrelated target work and never copies ignored runtime state accidentally.

## Workflow

1. Identify source and target paths explicitly. Inspect both with `git status --short --branch`, current branch, remotes, and the intended source path.
2. Check whether the target path already exists and whether the target worktree has unrelated modifications. Do not reset, clean, stash, or overwrite those changes without explicit direction.
3. Prefer tracked content from the source commit over a recursive working-tree copy. For a path that should match `HEAD`, use `git archive --format=tar HEAD <path> | tar -x -C <target>` or an equivalent tracked-file method. This excludes credentials, databases, caches, sessions, logs, and other ignored runtime state.
4. Stage only the intended transferred path. Review `git diff --cached --name-status` and `git diff --cached --stat`; verify that no unrelated target files are staged.
5. Commit with a focused message describing the transfer. Keep the import in its own commit when practical.
6. Push the exact branch only after verifying the commit, remote, and branch. Verify the remote ref after pushing. If authentication or network setup blocks the push, report the exact blocker and preserve the local commit; never claim success.

## Dotfiles and Agent Setups

Treat dotfiles and agent homes as mixed portable/runtime trees. Portable configuration, prompts, and skills may be tracked, while secrets, OAuth files, session databases, logs, caches, and generated state must remain local. Follow the source repository's `.gitignore` and use its tracked file list as the transfer boundary.

## Verification Checklist

- Source and target repositories were inspected before mutation.
- Target pre-existing changes remain present and unstaged unless intentionally included.
- Only the intended path appears in the new commit.
- The source tracked-file scope matches the staged transfer scope.
- Commit hash and branch are recorded.
- Push result is verified independently; a failed push is clearly reported.

Detailed command patterns and the authentication-blocked push example are in `references/tracked-content-transfer.md`.

## Pitfalls

- Do not use `cp -a` on an agent home or dotfiles tree unless runtime and secret files have been explicitly excluded.
- Do not use `git add .` in a dirty target worktree.
- Do not force-push or rewrite the target branch merely to make histories align.
- A local commit is not a pushed commit; verify the remote ref before reporting completion.
