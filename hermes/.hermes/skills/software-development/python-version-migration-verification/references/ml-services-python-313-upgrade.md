# ML-services Python 3.13 upgrade recipe (Astra Digital Mobil / OLX Autos ml-services)

Condensed platform recipe from Confluence "Python Upgrade to Version 3.13" (space ADM, page
1706688513, v5, 2026-08-20) plus the DWH-6088 (ml-pricing) implementation pattern. This is the
authoritative in-org guidance for modernizing python services on the platform; when a migration
task references that Confluence page, use this as the working recipe.

Why the upgrade: EKS 1.34 is the last EKS version supporting CGroup V1; Python 3.13 is the stable
release with accurate logical resource allocation visibility (`os.process_cpu_count`), supported
until Oct 2029.

## The 5 steps

1. **Upgrade the Python runtime**
   - Adopt uv: `uv init --python 3.13`; migrate main libs from `requirements.txt` via `uv add`; main
     deps live in `pyproject.toml`, resolved deps in `uv.lock`; use `uv run` as the command prefix.
     Sample commit: ml-services/spectrum `95cde3f3`.
   - pyupgrade lint via ruff: `uv add --dev ruff`; `[tool.ruff.lint] select = ["UP"]`;
     `uv run ruff check` / `uv run ruff check --fix`. Sample commit: spectrum `ddcb719f`.
   - Docker base image: recommended = platform private-registry python images
     (gitlab.com/olxautos-id/docker-images/python); sample `Dockerfile.base` in spectrum; custom
     base-image instructions on branch `DWH-5839/upgrade-python-3.13`. dind CI may need a newer
     docker version for py3.13 builds.
   - File recap: `pyproject.toml`, `uv.lock`, `Dockerfile`, `.gitlab-ci.yml`.
2. **Upgrade in-house submodules**
   - `ml-auth-client`: MR #56 — upgrade child deps (Django, Redis), deprecate `redis-py-cluster`,
     use redis >= 5.
   - `log`: MR #12 — Datadog `trace_id` in every log line (`dd_trace_filter` /
     `%(dd_trace_fragment)s` in `conf.py`), explicitly "work in python 3.13". Branch name:
     `DWH-5895/upgrade-python-3.13`, head commit `3dbfa70` (verified via `git ls-remote`).
3. **Upgrade 3rd-party libs** (target-version table highlights): celery 5.6.3 (py3.13 since 5.5),
   django 5.2 (py3.13 since 5.1), djangorestframework 3.17 (py3.13 since 3.16),
   django-cors-headers 4.9 (py3.13 since 4.7), redis 5.3, uwsgi 2.0.31 (py3.13 build since 2.0.27),
   ddtrace 4.12.1 (py3.13 since 3.0), requests 2.34.2, PyYAML 6.0.3, prometheus-client 0.26.0,
   gevent 26.7.0.
   - Django 5 codemod: `uv add --dev django-codemod`; `uv run djcodemod run --removed-in 4.0 [DIR]`.
4. **Unit / integration / E2E tests** — identify hot modules/APIs via Datadog; use production payload
   samples as test cases (capture real payloads, replay as fixtures); local infra via docker-compose;
   README must document how to run the project.
5. **Monitoring/observability** — `ddtrace-run` or `import ddtrace.auto`; Celery distributed tracing
   via `DD_CELERY_DISTRIBUTED_TRACING`; `log` submodule trace id (MR #12) to correlate Datadog trace
   with ClickHouse logs.

## uv adoption in a legacy Django app (DWH-6088 pattern)

- `pyproject.toml`: `[project] requires-python = ">=3.13"`, `package-mode = false` (it is an app, not
  a package). Dependencies = the floors from `requirements.txt` plus `uwsgi` (the runtime server that
  was previously pip-installed separately in the Dockerfile). Dev group:
  `[dependency-groups] dev = ["ruff>=0.16", "ty>=0.1"]` — project-declared tools per user convention
  (isolated `uvx` fallback if a tool won't resolve).
- `uv.lock`: `uv python install 3.13; uv lock --python 3.13` — uv fetches a managed CPython 3.13 even
  when the system interpreter is older (e.g. 3.12). Floors resolve upward (ddtrace -> 4.x, redis ->
  5.x, cors -> 4.9), which matches Step 3 targets without explicit floor edits.
- Dockerfile pattern (both app and cron images):
  ```dockerfile
  COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/
  ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy UV_PROJECT_ENVIRONMENT=/usr/local
  COPY pyproject.toml uv.lock ./
  RUN uv sync --frozen --no-dev --no-install-project
  COPY . .
  ```
  `UV_PROJECT_ENVIRONMENT=/usr/local` makes the `uwsgi` binary and `ddtrace.sitecustomize` import
  resolve via PATH/site-packages, so the existing `CMD`/uwsgi ini and the `import=ddtrace...` line
  keep working unchanged. Keep legacy side installs (e.g. `pip install newrelic` in the cron image)
  when they are intentionally retained artifacts. CI: pre-pull `docker pull ghcr.io/astral-sh/uv:latest`
  before `docker build`; docker 24.0.9 dind is fine for py3.13.
- Contract-test the Dockerfiles (TDD): unit tests assert `ghcr.io/astral-sh/uv`, `uv sync --frozen`,
  `--no-install-project`, `COPY pyproject.toml uv.lock ./` ordered before sync, and absence of
  `pip install -r requirements.txt`. See ml-pricing `tests/test_dockerfile_main.py` /
  `test_dockerfile_cron.py`.
- Local verification: `uv sync --dev --no-install-project --frozen`; `uv run ruff check` (exclude
  `.venv*` and submodules); `uv run ty check` on app packages; report lint and type findings
  **separately** from test results, classifying pre-existing legacy findings vs introduced ones.
- Scripts/README: replace `source .venv-3.13/bin/activate` with `uv run python ...`.
- Known test-harness blocker pattern: pre-existing edge-case tests with unconfigured executor mocks
  can hang / OOM (exit 137) — record honestly, do not fix out of scope.

## Finding the migration-compatible submodule version (git technique)

The local submodule checkout often predates the migration branch. Do not guess the target:

```bash
git -C log remote -v                                  # confirm origin URL
git -C log ls-remote origin                           # refs incl. refs/merge-requests/N/head
git -C log log --oneline <current>..<candidate>       # candidate commits (objects are usually
                                                      # already mirrored under .git/modules/<sub>)
git -C log diff --stat <current>..<candidate>
git -C log show <candidate>:log/conf.py | grep -i trace   # verify the feature actually landed
```

Pattern: an MR-head branch named `DWH-*/upgrade-python-3.13` IS the migration version (e.g. ml-log
MR #12 = `DWH-5895/upgrade-python-3.13` = `3dbfa70`). Then `git -C <sub> checkout <sha>`, re-run the
app's focused tests (the submodule may change middleware/logger contracts — verify `RequestIDMiddleware`
still sets the uwsgi logvars the app's ini logformat consumes), `git add <sub>`, commit the pointer.
If remote `master` is ahead of `develop`, stay pinned to the exact MR head commit.

## Environment gates for payload capture (user convention)

- ml-services settings convention: `os.getenv("ENV")` in {"prd", "stg"}; unset locally -> SQLite.
- DWH-6088 requirement: capture "valid request payloads" (HTTP 200) via the `log` submodule logger in
  STG **only**:
  ```python
  LOG_VALID_REQUEST_PAYLOAD = os.getenv("ENV") == "stg"
  ```
  PRD stays silent (also reduces PII/log volume). The `log` submodule's `RequestIDMiddleware` already
  logs POST payloads on >=500; the app-level `core` middleware logs on 200 — gate the 200 branch with
  the setting. Captured STG payloads become offline test fixtures (Step 4 of the doc).
- User verifies Python repos with ruff linting AND ty type checking (project-declared tools, isolated
  uvx fallback), findings reported separately from test results.
