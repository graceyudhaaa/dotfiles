# GitLab MR security-remediation recipe

Use this when an MR is blocked by dependency/vulnerability discussions or container/IaC findings.

## 1. Enumerate the actual blockers

Read all MR discussions through the GitLab API and filter `resolvable == true` and `resolved == false`. Group duplicate scanner notes by package/CVE/finding before editing; do not mistake a large comment count for a large number of unique defects. Capture the MR SHA, source branch, target branch, `has_conflicts`, and `blocking_discussions_resolved` before making changes.

## 2. Fix dependency findings at the resolver level

For each vulnerable package, identify its reverse dependencies before adding a direct constraint:

```bash
uv tree --locked --invert --package <package>
```

Use the fixed-version bounds from the scanner, then regenerate the lockfile with the project’s authenticated indexes:

```bash
export UV_INDEX_GITLAB_USERNAME=oauth2
export UV_INDEX_GITLAB_PASSWORD="$GITLAB_MCP_TOKEN"
uv lock --upgrade-package <package> ...
uv lock --check
uv pip check --python .venv/bin/python
```

If a private parent package pins an incompatible dependency range, upgrade that parent to a compatible release rather than forcing an invalid lockfile. Keep the security minimums in `pyproject.toml` when the vulnerable package is transitive and the minimum is a runtime requirement.

## 3. Address common container scanner findings

For Dockerfiles, verify the actual base image before pinning apt packages. Prefer an immutable base digest and a valid exact package version. Common remediations are:

- explicit `USER` with a prepared writable runtime directory;
- `HEALTHCHECK` that performs a local import or other cheap non-network probe;
- `PIP_NO_CACHE_DIR=1` plus the package manager’s no-cache option;
- `rm -rf /var/lib/apt/lists/*` in the same layer as apt installation;
- explicit apt package version pinning.

Add contract tests for these policy requirements so the scanner fixes remain intentional.

## 4. Reconcile the target branch before declaring mergeability

After pushing the fix, fetch the current MR target. If GitLab reports a conflict, merge the target snapshot into the feature branch, regenerate `uv.lock` from the merged `pyproject.toml`, run focused tests again, and push the merge commit. Do not hand-edit a large lockfile conflict.

## 5. Verify before resolving discussions

Run focused tests, `git diff --check`, lock/package checks, Docker static checks, and at least the relevant local image build. A heavyweight optional image may be impractical locally; report it as unverified rather than claiming success. Never trigger AWS/staging/manual deployment jobs without explicit readiness.

Only after the fix is pushed, resolve the old discussions through the GitLab API. Then re-read the discussions and MR object and verify:

- all resolvable discussions are resolved;
- `blocking_discussions_resolved == true`;
- `has_conflicts == false`;
- `merge_status`/`detailed_merge_status` are mergeable;
- the newest pipeline SHA equals the pushed commit.

## Authentication hygiene

For private Git operations, use a temporary `GIT_ASKPASS` helper that reads the token from `GITLAB_MCP_TOKEN`; use `https://oauth2@gitlab.com/...` without embedding the token in the URL. Remove the helper afterward. Never print tokens, put them in remotes, or include them in commit messages/logs.
