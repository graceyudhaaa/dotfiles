# Rebasing / Merging a Feature Branch onto a Teammate's Branch

When your feature branch depends on an unmerged teammate branch (e.g. you build on
their dynamic-category work), you must integrate their branch before continuing.
This reference covers the safe sequence and the conflict patterns that recur.

## 1. Decide strategy first (ask the user if unsure)

- **Merge** `origin/<teammate>` into your branch: preserves history, no force-push,
  but your MR will include the teammate's commits. Preferred when the teammate's MR
  will land first or the MRs are coupled.
- **Wait for teammate MR to merge into `develop`**, then merge `origin/develop`:
  cleanest when your MR must contain only your ticket + already-merged develop.
- **Rebase** onto `origin/<teammate>`: linear history, but rewrites your pushed
  branch and needs `git push --force-with-lease`. Only after confirming nobody else
  depends on your remote branch.

The user may prefer rebase for a linear stack even when the branch is pushed —
do not assume merge; ask if the choice is not explicit.

## 2. Measure divergence before touching anything

```bash
git fetch origin <your-branch> <teammate-branch>
git rev-list --left-right --count origin/<your>...origin/<teammate>   # ahead / behind
git merge-base origin/<your> origin/<teammate>
git log --oneline origin/<teammate>..origin/<your>    # commits you bring
git log --oneline origin/<your>..origin/<teammate>    # commits they bring
```

## 3. Backup branch before a rebase (always)

```bash
git branch backup/<branch>-before-rebase HEAD
# after success: git branch -D backup/<branch>-before-rebase
# recovery: git rebase --abort (or git reset --hard backup/<branch>-before-rebase)
```

## 4. Rebase and resolve conflicts

```bash
git rebase origin/<teammate>
# on conflict: resolve, git add <files>, git rebase --continue
# user decides abort: git rebase --abort  (restores branch to pre-rebase tip)
```

Then verify: `git status --short --branch`, `git log --oneline --decorate -n 5`,
`git diff --check`, `git diff origin/<teammate>..HEAD --stat`.

## 5. Recurring conflict pattern: both branches add keys to the SAME section

Both sides often add disjoint settings/keys to the same config block (one adds
`polaris_host`/`chunk_size_polaris`, the other adds `category_l1_str`/`custom_user_attributes`).
These "both sides add" conflicts are usually **keep-both** resolutions: retain your
block AND the teammate's block, in a sensible order.

### Pitfall: patch tool + conflicted config files

- The `patch` tool refuses to write a file whose content fails syntax validation
  (e.g. `.toml` with `<<<<<<<` markers elsewhere) — the file stays untouched.
- When conflict blocks are IDENTICAL across sections (dev + prd), a patch hunk
  matching one block matches N places; require unique context (neighboring lines,
  e.g. the `polaris.stg` vs `polaris.prd` URL) or use `replace_all=true`.
- Auto-resolving with `sed -i` / `grep -c` etc. can be **denied by the user**
  mid-rebase. Do NOT retry or rephrase a denied command. Fall back to asking the
  user how to resolve the conflict (keep both / keep mine / keep theirs / abort),
  then edit with the patch/write tools per their choice.

## 6. Post-abort state check

After `git rebase --abort`:

```bash
git status --short --branch          # should show your pre-rebase state
git log --oneline -n 3               # tip must equal the backup branch
```

Leave the backup branch in place until the integration is confirmed; deleting it
early removes the only recovery point.
