# GitLab Docker Context Verification

Use this checklist when a GitLab Docker log contradicts the current repository.

## Local and remote identity

```bash
git status --short --branch
git log -4 --oneline --decorate
git rev-parse HEAD
git ls-remote origin refs/heads/<branch>
```

The local commit and remote branch SHA should match before diagnosing the runner.

## Source-value comparison

```bash
git grep -n 'FROM python\\|bullseye\\|bookworm' HEAD -- Dockerfile .gitlab-ci.yml || true
git grep -n 'FROM python\\|bullseye\\|bookworm' origin/<branch> -- Dockerfile .gitlab-ci.yml || true
```

If the build log reports `bullseye` but both `HEAD` and `origin/<branch>` report `bookworm`, the failed job used an older pipeline or a different checkout. Start a new pipeline from the fix SHA; do not retry the old job.

## Minimal regression contract

A static test can protect a base-image correction without private registry credentials:

```python
from pathlib import Path

DOCKERFILE = Path("Dockerfile").read_text(encoding="utf-8")


def test_dockerfile_uses_supported_debian_family():
    assert "python:3.12-slim-bookworm AS base" in DOCKERFILE
    assert "python:3.12.6-slim-bookworm AS runtime" in DOCKERFILE
    assert "bullseye" not in DOCKERFILE
```

Run it before and after the source edit to establish RED/GREEN evidence.

## Build limitations

A full build may require private package-index credentials. Check presence without printing values:

```bash
python3 - <<'PY'
import os
print(bool(os.environ.get("ARTIFACTORY_EMAIL") and os.environ.get("ARTIFACTORY_TOKEN")))
PY
```

If credentials are absent, report the build as not executed. Do not substitute a fabricated build result; static tests, Docker availability, and source/remote SHA checks are separate evidence layers.
