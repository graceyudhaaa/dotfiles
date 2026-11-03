# Python 3.13 and uv image migration

Use this checklist when a Python service is moved from pip/requirements.txt to uv and a newer Python base image.

## Build contract

1. Inspect `pyproject.toml`, `uv.lock`, Dockerfile, and CI build command.
2. Regenerate and validate the lockfile before building:

```bash
uv lock
uv lock --check
```

3. Copy `pyproject.toml` and `uv.lock` before application source so dependency layers remain cacheable.
4. Install production dependencies reproducibly:

```dockerfile
RUN uv sync --frozen --no-dev --no-install-project
```

5. For native extensions, include their actual Debian build prerequisites. `mysqlclient` on Debian commonly needs `gcc`, `default-libmysqlclient-dev`, `build-essential`, and `pkg-config`.
6. Avoid raw `pip` in a PEP 668 environment and do not print private index credentials or deploy keys.

## Runtime smoke contract

Build and run a disposable container with non-secret test settings:

```bash
docker build --progress=plain -t service:test -f path/to/Dockerfile .
docker run --rm \
  -e ALLOWED_SITES=<site> \
  -e <SERVICE>_HOST=http://localhost:8000 \
  -e ENV=test -e VERSION=1 -e ORION_ENABLE=false \
  service:test sh -lc '
    uv sync --dev --frozen &&
    uv run python --version &&
    uv run python manage.py check &&
    uv run pytest -q
  '
```

Use the source-defined environment variable names; do not infer a generic variable name from the service name. A production image may intentionally omit pytest, so installing the dev group inside `docker run --rm` is a valid ephemeral test approach; a dedicated test stage is preferable when this becomes CI policy.

Verify that `uv run` is used after synchronization. A bare `python` may resolve outside `/code/.venv`, especially when the virtualenv was created against a different interpreter.

## Evidence reporting

Report these separately:

- image build result and image tag;
- interpreter version from inside the image;
- application/system check result;
- full test result;
- applicable test result when a test requires an intentionally absent service;
- lint, lock, and diff checks.

A Redis/cache warning caused by an unavailable local service is not equivalent to a successful cache integration test. If import-time client initialization prevents local startup after a dependency upgrade, catch the client-specific connection exception or introduce a lazy boundary only when that matches the existing optional-service behavior, then add the client exception class to the declared dependency-compatible imports.

Do not call the suite green when tests fail because mocks target a different seam from production. Preserve the failure names and explain the boundary mismatch; fix those tests in a separate scoped change unless the migration explicitly owns the behavior.
