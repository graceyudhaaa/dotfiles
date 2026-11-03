# Branch Recovery and Verification Recipe

Use this recipe when delegated work was accidentally written or committed on a protected branch.

## Before recovery

Confirm the checkout is no longer being modified by a writer. Capture the current refs and status:

```bash
git status --short --branch
git branch --show-current
git log --oneline --decorate --max-count=8
git branch --list
```

Do not reset while another agent is still writing to the same worktree.

## Preserve work and restore the protected branch

Replace the placeholders with the actual feature and protected branch names:

```bash
feature='feat/<short-description>'
protected='main'

# Preserve the exact current history on the feature branch.
git switch -c "$feature"

# Preserve tracked, staged, and untracked work such as plans and tests.
git stash push --include-untracked -m 'preserve delegated feature work'

# Restore only the protected branch.
git switch "$protected"
git reset --hard "origin/$protected"

# Return to the feature branch and restore work.
git switch "$feature"
git stash pop
```

If the feature branch already exists, create a temporary preservation branch at the current `HEAD` first, then rename or merge deliberately. Do not guess branch names.

## Clean and verify

Remove generated caches only after checking they are disposable. Then verify both refs:

```bash
python3 - <<'PY'
from pathlib import Path
import shutil
for root in (Path('tests'), Path('pipelines'), Path('src')):
    if root.exists():
        for cache in root.rglob('__pycache__'):
            if cache.is_dir():
                shutil.rmtree(cache)
        for pyc in root.rglob('*.pyc'):
            if pyc.is_file():
                pyc.unlink()
PY

git status --short --branch
git show "$protected" --no-patch --oneline
git show "origin/$protected" --no-patch --oneline
git show "$feature" --no-patch --oneline
git log --oneline "origin/$protected..$feature"
```

The protected branch should resolve to the same commit as its remote base. The feature-only log should contain the preserved implementation commits. The plan may remain untracked, but it must not be on the protected branch checkout or in an implementation commit unless explicitly requested.

## Parent-side subagent verification

For each reported child commit:

```bash
git cat-file -t <sha>
git show --stat --oneline <sha>
git diff-tree --no-commit-id --name-status -r <sha>
```

Then run the focused canonical tests and a compile check from the parent checkout. Treat an ad-hoc temporary script as supplementary evidence, not as a replacement for the repository test suite.
