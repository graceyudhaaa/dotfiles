# Rebase Conflict Patterns

This reference records a reusable pattern from a branch rebase involving a SageMaker-style pipeline, `.gitignore`, and `uv.lock`.

## Pipeline conflict

When the target branch adds or changes an existing processing step while the replayed branch adds a second integration step:

1. Read the target and replayed versions plus the replayed commit message.
2. Preserve target-side inputs and outputs that are required by its job.
3. Add the new processing step from the replayed branch with its processor, code path, inputs, and arguments.
4. Include both steps in the pipeline graph when they are distinct required behaviors. Keep dependency order explicit: upstream load, segmentation, existing integration, new integration.
5. Normalize formatting only after the semantic union is correct.

Do not resolve this pattern with `git checkout --ours` or `git checkout --theirs`; either choice can silently drop a pipeline path.

## Ignore-file conflict

Preserve existing repository-wide ignores, then append focused fixture exceptions or generated-artifact rules. For a broad CSV ignore, use a directory exception followed by exact file exceptions so only intended fixtures become trackable. Confirm that the resulting file contains no conflict markers.

## Lockfile conflict

Treat a lockfile conflict as structured dependency data. If each side adds a valid independent project dependency, preserve both entries without duplication. If the conflict spans package metadata or dependency resolution rather than one list entry, regenerate with the project’s lock tool after resolving the project manifest. Run a lockfile parse or project check when available.

## Verification pattern

After the final `git rebase --continue`, verify all of the following:

- the worktree is clean apart from explicitly pre-existing ignored material;
- `git diff --check origin/<target>..HEAD` is clean;
- tracked source/configuration contains no conflict markers;
- `git merge-base --is-ancestor origin/<target> HEAD` succeeds;
- syntax checks or focused tests run, with unavailable test tooling reported separately;
- no push is claimed unless an explicit push was requested and then read back or otherwise verified.
