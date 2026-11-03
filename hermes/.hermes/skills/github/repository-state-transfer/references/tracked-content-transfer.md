# Tracked-content transfer recipe

Use this when the source contains an agent home, dotfiles package, or other tree with both portable files and ignored runtime state.

## Inspect before copying

```bash
git -C /path/source status --short --branch
git -C /path/source remote -v
git -C /path/target status --short --branch
git -C /path/target remote -v
git -C /path/source ls-files path/to/package
```

A dirty target is not a reason to reset it. Record the existing changes and keep them separate from the import.

## Copy only tracked source content

From the source repository, archive the committed path and extract it into the target repository:

```bash
git -C /path/source archive --format=tar HEAD path/to/package \
  | tar -x -C /path/target
```

This avoids copying ignored `.env` files, OAuth credentials, session stores, databases, logs, caches, and generated state. If the source working tree intentionally contains uncommitted tracked changes that must be transferred, review and export those files explicitly rather than broad-copying the tree.

## Stage and verify scope

```bash
git -C /path/target add path/to/package
git -C /path/target diff --cached --name-status
git -C /path/target diff --cached --stat
git -C /path/target commit -m "feat: add <setup> configuration"
```

The staged name list should contain only the requested package. Existing unrelated modifications should still appear under `git status` but not under `git diff --cached`.

## Push verification

```bash
git -C /path/target push origin <branch>
git -C /path/target status --short --branch
git -C /path/target log -1 --oneline --decorate
git -C /path/target ls-remote --heads origin <branch>
```

If push fails because HTTPS credentials, `gh`, SSH, or a token are unavailable, stop after recording the exact error. The reliable result is a committed local change with an explicit push blocker—not a claim that the remote was updated.
