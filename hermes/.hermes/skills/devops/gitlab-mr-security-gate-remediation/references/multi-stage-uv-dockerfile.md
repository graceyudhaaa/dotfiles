# Multi-stage uv builds with a pure runtime stage

Use when migrating a service to uv and the final image must stay lean — "pure python", no uv binaries in the runtime (avoids bloat, satisfies users who explicitly ask for it).

## Layout

Builder stage installs into a dedicated venv; runtime stage is the stock python image with the venv copied in:

```dockerfile
# syntax=docker/dockerfile:1
FROM ghcr.io/astral-sh/uv:python3.13-bookworm-slim AS builder

WORKDIR /app
# build deps (pkg-config, libhdf5-dev, build-essential, libgomp1, liblapack-dev,
# libblas-dev, default-libmysqlclient-dev) installed with pinned versions

ENV UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_PROJECT_ENVIRONMENT=/opt/venv

COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project   # package-mode=false app

COPY . .

FROM python:3.13-slim-bookworm AS runtime

WORKDIR /app
# runtime libs only (no build toolchain, no pkg-config)

COPY --from=builder /opt/venv /opt/venv
ENV PATH="/opt/venv/bin:${PATH}"

COPY . .

USER appuser   # RUN useradd --create-home --uid 10001 appuser

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
    CMD ["/opt/venv/bin/python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/health/', timeout=3)"]

CMD ["uwsgi", "--ini", "ml-pricing-service.ini"]
```

## Why it works

- The venv's `bin/python` is a symlink into the base image's layout; since builder and runtime share the same base (`bookworm`), the copied venv resolves correctly.
- `PATH` prefix makes `uwsgi` / `python` / `ddtrace` resolve from the venv; `ddtrace.bootstrap.sitecustomize` import in a uwsgi ini keeps working.
- Build toolchain and uv's cache stay in the builder layer; the runtime layer is the stock slim python image.

## Gotchas

- Tag the astral image by python variant (`uv:python3.13-bookworm-slim`), not `uv:latest`.
- Non-root `USER appuser` breaks servers that force root: update uwsgi ini `uid = appuser` / `gid = appuser` or startup fails.
- `HEALTHCHECK NONE` is the correct form for one-shot cron images.
- One-shot cron images need no extra runtime libs beyond what the DB client needs (`libgomp1`, `default-libmysqlclient-dev`).
- If a retired agent was installed standalone (e.g. `newrelic`), delete the line instead of pinning it — monitoring is Datadog-only (`ddtrace`), and removing it clears pip-cache + pip-pin scanner threads at once.
- `.dockerignore` must exclude local venvs (`.venv*`), `.git`, caches, plan dirs — otherwise `COPY . .` ships 2+ GB of context into every build.
- Never verify a build with `docker build ... | tail && echo OK`: the pipe masks the exit code (echo runs even on failure). Log to a file, check the status explicitly, or run the command bare.
