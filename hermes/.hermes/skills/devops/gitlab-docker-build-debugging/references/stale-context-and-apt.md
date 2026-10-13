# Stale build context versus expired APT metadata

## Symptom

GitLab logs show a Dockerfile line installing runtime packages and fetching `bullseye-security`, while the checked-out Dockerfile has already moved to Bookworm.

## Verified diagnostic

Compare the repository, remote branch, and job revision:

```bash
git rev-parse HEAD
git ls-remote origin refs/heads/<branch>
git show HEAD:Dockerfile | grep '^FROM '
```

Then compare with the job's `CI_COMMIT_SHA` and the `FROM` lines in the build log. If the branch contains Bookworm but the log contains Bullseye, the job is historical or uses a different branch/context. Create a fresh pipeline from the corrected SHA.

## Correct fix

Use an explicitly maintained Debian base in every Docker stage:

```dockerfile
FROM python:3.12-slim-bookworm AS base
FROM python:3.12.6-slim-bookworm AS runtime
```

Optionally use `--pull --no-cache` for the next controlled build. Do not disable APT validity checks as a workaround.

## Evidence boundaries

- SHA and `git show` prove intended source.
- Pre-build `grep '^FROM '` proves what the runner sees.
- Static tests prove obsolete tags are absent from repository files.
- A Docker build with credentials proves dependency installation and image assembly.
- ECR push or deployment requires separate direct verification.
