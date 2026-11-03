# uv adoption + multi-stage image hardening (verified recipe)

Session-proven from migrating ml-pricing (Django 5.2) to uv on Python 3.13 with scanner
compliance (Orca gate on GitLab). Complements `container-dependency-hardening.md` and the
"uv discipline" section of SKILL.md.

## uv lock gotchas

- `uv lock` resolves for the full `requires-python` range. A floor above a package's real
  published versions fails resolution: `ty>=0.1` is unsatisfiable (ty's latest is 0.0.75).
  Read the resolver error; cross-check PyPI JSON (`pypi.org/pypi/<pkg>/json` → `info.version`).
- Exact floors (`Django==5.2`) lock the OLDEST matching release → scanner CVE floods.
  Pin the latest patch of the intended minor (`Django==5.2.13`) and `uv lock --upgrade-package django`.
- Proactive scan: `uvx pip-audit --path .venv` (pip-audit cannot read uv.lock directly;
  osv-scanner's PyPI package ships no console script under uvx).
- `uv sync --dev --no-install-project --frozen` for a `package-mode = false` project.

## Multi-stage Dockerfile (pure-python runtime)

```dockerfile
FROM ghcr.io/astral-sh/uv:python3.13-bookworm-slim AS builder
WORKDIR /app
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy UV_PROJECT_ENVIRONMENT=/opt/venv
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project
COPY . .

FROM python:3.13-slim-bookworm AS runtime
COPY --from=builder /opt/venv /opt/venv
ENV PATH="/opt/venv/bin:${PATH}"
USER appuser            # RUN useradd --create-home --uid 10001 appuser
HEALTHCHECK ...         # app: urllib probe of the health route; one-shot cron: HEALTHCHECK NONE
CMD ["uwsgi", "--ini", "ml-pricing-service.ini"]
```

- venv python symlinks resolve because both stages share the same base image.
- uwsgi/ddtrace resolve via PATH; uwsgi ini must use the non-root uid/gid (names work).
- `.dockerignore` MUST exclude `.venv*`/`.git` — a 2.3GB context (local venvs) made
  builds crawl and bloated layers; assert exclusions with a contract test.
- Pin ALL apt packages; get versions from the ACTUAL base image
  (`docker run --rm <base> bash -c 'apt-get update -qq; apt-cache policy <pkg> | awk "/Candidate:/{print \$2}"'`).
  Scanners report unpinned packages one per scan — do it all up front.
- `docker build . | tail && echo OK` masks failures (tail's status wins) — check
  `${PIPESTATUS[0]}` or write to a log file.
- "Built" ≠ "runs": `docker run -p <port>:<port> <img>`, curl health, `docker logs | grep`
  for gating checks (e.g. payload-not-logged when the env flag is off).

## STG-only payload logging pattern

- Flag in settings: `LOG_VALID_REQUEST_PAYLOAD = os.getenv("ENV") == "stg"` (fail-safe:
  anything but the exact env string disables logging).
- Middleware gates the whole POST-logging block on `request.method == "POST" and
  settings.LOG_VALID_REQUEST_PAYLOAD` inside `contextlib.suppress(Exception)`; reviewer
  note: prefer reading the flag outside the suppress or via `getattr(settings, ..., False)`.
- Verify locally: run the image with ENV unset, POST a payload, assert `docker logs`
  contains zero payload fragments; the unit test mocks `core.middleware.logger`.
