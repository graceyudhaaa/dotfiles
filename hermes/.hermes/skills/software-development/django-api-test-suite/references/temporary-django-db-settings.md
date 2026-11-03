# Temporary Django test settings for mocked endpoint tests

Use only when Django's test runner cannot initialize because database environment variables are absent, and the focused endpoint test mocks database I/O rather than exercising ORM/backend behavior.

## Temporary settings module

Create a module outside the repository and set harmless placeholders needed to import project settings, then override every configured alias:

```python
import os

os.environ.setdefault("DB_NAME", "test_only")
os.environ.setdefault("DB_HOST", "127.0.0.1")
os.environ.setdefault("DB_HOST_READER", "127.0.0.1")
os.environ.setdefault("DB_USERNAME", "test_only")
os.environ.setdefault("DB_PASSWORD", "test_only")
os.environ.setdefault("ALLOWED_REGION_SITECODES", "test_site")

from project.settings import *  # noqa: F403,E402

DATABASES = {
    alias: {"ENGINE": "django.db.backends.sqlite3", "NAME": ":memory:"}
    for alias in DATABASES
}
```

Replace the settings module and environment variable names with the repository's actual contract. Never put real credentials in this file or commit this override.

## Run and interpret

```bash
PYTHONPATH="$tmpdir:$PWD" uv run pytest \
  --ds=temporary_test_settings --nomigrations \
  path/to/test_module.py::TestClass::test_name -q
```

- Use this only when ORM behavior is mocked or otherwise not under test. Passing proves the test path under the temporary backend, not production database compatibility.
- `--nomigrations` is appropriate only if the focused test does not need migration-created schema; do not use it to mask schema or migration failures.
- Do not report a full SQLite run as the canonical suite. Isolate the target and use the intended backend for database-specific contracts.
- Inspect app startup/import hooks before broad checks: Django checks may trigger external setup if apps create clients or load remote configuration. Distinguish read-only probes from state-changing operations.
- Keep the module outside the checkout and remove it after verification.
