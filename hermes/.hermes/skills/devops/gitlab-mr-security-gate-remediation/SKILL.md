---
name: gitlab-mr-security-gate-remediation
description: "Use when a GitLab MR is blocked by security-scan findings."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [gitlab, mr, security, orca, cve, docker, uv, remediation]
    related_skills: [branch-safe-multi-agent-development, project-reconnaissance, test-driven-development]
---

# GitLab MR Security-Gate Remediation

Use when an MR is blocked by scanner findings: Orca-style CNAPP gates, container-lint threads (HEALTHCHECK/USER/apt pins), or dependency CVEs in a lockfile.

## Diagnose the gate first

- Fetch MR discussions: `GET /projects/:id/merge_requests/:iid/discussions`. Two kinds of notes exist:
  - **Orca Security Scan Summary** (non-resolvable, one per pipeline SHA): a table with IaC / SAST / Secrets / Vulnerabilities check statuses and a `<details>` CVE table (package, file, CVE ID, installed, fixed). The newest summary row is authoritative; older `Failed` rows are historical.
  - **Resolvable per-finding threads** (author e.g. `devopsADMO`): container-lint items — HEALTHCHECK missing, USER missing, pip cache, unpinned apt/pip packages.
- Pipeline shows `failed` but every visible job is `success` (e.g. only `semgrep-sast-0`)? That is an external security gate marking the pipeline failed — not a broken job. Do not chase a phantom job.
- `detailed_merge_status: "not_approved"` with `blocking_discussions_resolved: true` and no conflicts = only the human approval remains.

## Dependency CVEs in uv.lock

Exact floors resolve to the oldest patch (`Django==5.2` → 5.2.0). Fix at the resolver level:

```bash
uv lock --upgrade-package <pkg>          # or -p <pkg>@<fixed-version>
uv sync --dev --no-install-project --frozen
uvx pip-audit --path .venv               # expect: No known vulnerabilities found
```

- Take the highest patch in the same minor from the scanner's fixed-version column (e.g. Django 5.2 → 5.2.13) to keep the platform-compliant line.
- `osv-scanner` on PyPI ships no console script — `pip-audit` is the local gate. `uv pip index versions` does not exist (uv 0.11); use `https://pypi.org/pypi/<pkg>/json` for latest versions.
- If a private parent pins an incompatible range, upgrade the parent, not the lock.

## Container-lint threads iterate package-by-package — pin everything at once

The scanner flags one unpinned package per file per run, then the next after the fix. Break the loop:

- Query candidate versions from the real base image: `docker run --rm <base> bash -c 'apt-get update -qq >/dev/null 2>&1; for p in <pkgs...>; do echo "$p: $(apt-cache policy $p | awk "/Candidate:/{print \$2}")"; done'` — expect epoch-prefixed pins (`gcc=4:12.2.0-3`), which apt accepts verbatim.
- Pin every apt package in every `apt-get install` (builder AND runtime stages).
- For flagged `pip install` lines: add `--no-cache-dir`, or delete the install entirely if the agent is retired (e.g. legacy `newrelic` when monitoring is Datadog-only) — that clears pip-cache and pip-pin threads at once.
- Add Dockerfile contract tests asserting pins + USER + HEALTHCHECK so the fixes stay intentional (TDD: RED first).
- Non-root `USER appuser` requires updating server configs that force root (uwsgi ini `uid/gid`) or startup fails.
- `HEALTHCHECK NONE` is valid for one-shot cron images.

## Verify and reconcile

- Re-fetch discussions + MR after pushing: zero unresolved resolvable threads, `blocking_discussions_resolved: true`, `has_conflicts: false`, newest pipeline SHA == pushed commit.
- `#orca-skip-pipeline` as an MR comment skips the gate — only for consciously accepted findings (e.g. base-image CVEs awaiting an upstream bump), and say so in the thread.
- Remote "rebase" force-updates the branch with new SHAs; push fails non-fast-forward. Reconcile: `git fetch origin && git reset --hard origin/<branch> && git cherry-pick <local-only-commit>`, re-verify, push.
- Never trigger staging/deploy jobs without explicit user readiness.

## Pitfalls

- Trusting `docker build ... | tail && echo OK` — the pipe masks the build's exit code; log to a file and check the status explicitly.
- Not checking `.dockerignore` — local venvs can ship 2+ GB into the build context (slow builds, fat images); contract-test `.venv*`/`.git`/caches.
- Patching the first flagged package only, then re-triggering the scan repeatedly (whack-a-mole) — pin all packages up front.
