# Database-free Django contract tests

Use this pattern for pure middleware, resolver, and settings behavior that does not need ORM/backend semantics. It is especially useful when importing Django configuration requires environment variables but local MySQL is unavailable.

## Test shape

- Use ordinary pytest functions and Django `RequestFactory` for request/middleware behavior. Avoid Django `TestCase` and DRF `APITestCase` unless the test genuinely needs a database; their lifecycle may trigger `django_db_setup` even when the target logic is pure.
- Use pytest-django's `settings` fixture to isolate per-test overrides such as `ALLOWED_REGION_SITECODES`.
- Assert positive and negative cases: accepted configured values, absent/invalid values, special-path fallback, and rejection on ordinary paths. Exercise the middleware callable as well as its narrow resolver when status/body/handler invocation is part of the contract.
- Keep expected allowlists/exemptions literal in the test and assert the implementation set equals that expected set. Do not generate all expectations from the implementation constant itself, or removed cases will disappear from test coverage unnoticed.
- For environment-derived defaults, use a subprocess with the target environment variable explicitly removed. Supply only harmless dummy values for other mandatory settings; assert both the default and derived config (for example, database name), and test a separate explicit environment override. This avoids mutating Django's process-global settings module and makes the environment boundary explicit.
- For a resolver, cover both missing/empty fallback inputs and explicit values for each routing direction.

## Running in an environment with required settings

Provide non-secret placeholders for settings required during Django initialization, then run the focused module. Example for a project whose settings require these keys:

```bash
env -u SITE_CODE \
  ALLOWED_REGION_SITECODES=olxmx \
  DB_NAME=aip DB_HOST=127.0.0.1 DB_HOST_READER=127.0.0.1 \
  DB_USERNAME=test DB_PASSWORD=test \
  .venv/bin/pytest -q test/service/test_site_code_defaults.py
```

The focused tests should not connect to the placeholder database. A passing result proves the pure contract only, not DB connectivity, migrations, or the full integration suite. Run Ruff on the new test module and `git diff --check` as separate quality checks.

## Baseline comparison caution

When comparing a new regression suite against a pre-fix commit, ensure that revision can complete test discovery first. A collection/bootstrap failure from unrelated app startup or a missing repository component is not a red test demonstrating the regression. Report that comparison as inconclusive; use assertion-level failure evidence or the exact fixed revision's test run instead.