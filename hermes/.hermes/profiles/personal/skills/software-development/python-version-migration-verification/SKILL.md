---
name: python-version-migration-verification
title: Python Version Migration Verification
description: "Verify Python upgrade compatibility for any Python project, with optional Django checks."
---

# Python Version Migration Verification

## Trigger
Use when upgrading a Python project from one version to another, validating a new runtime/container, or assessing whether a library, CLI, worker, API, notebook, or Django service is ready for a target Python version.

## Scope
This is a framework-agnostic workflow. Treat Django as one optional adapter, not the default. Detect the project's actual tooling and run the checks it supports:

- Packaging/config: `pyproject.toml`, `setup.cfg`, `tox.ini`, `noxfile.py`, `requirements*.txt`, `Pipfile`, `poetry.lock`, `uv.lock`
- Test runners: pytest, unittest, tox, nox, Django test runner
- Applications: CLI entry points, ASGI/WSGI apps, workers, scheduled jobs, notebooks
- Optional framework checks: Django, Flask/FastAPI/Starlette imports and app startup, or project-specific health checks

## Approach

Run these passes, recording commands, versions, exit codes, and relevant output:

1. **Target interpreter and dependency metadata** — verify the interpreter actually used; inspect declared Python constraints and lockfiles.
2. **Static compilation/import checks** — compile project-owned Python files, then import the package/modules that should load at startup.
3. **Removed/deprecated API scan** — scan project code only, excluding `.venv`, `.git`, caches, build output, and vendored/third-party code.
4. **Tooling and quality checks** — run the configured linter/type checker when available; use `ruff`, `pyright`, `mypy`, or project-defined commands rather than inventing mandatory tools.
5. **Automated tests** — run the project's test command (`pytest`, `unittest`, `tox`, `nox`, or documented equivalent). Prefer focused smoke tests first, then the full suite.
6. **Runtime smoke test** — exercise the project's real boundary: CLI `--help`, package import, worker startup, ASGI/WSGI app creation, health endpoint, or a documented command. Keep external services mocked or explicitly classify failures as environmental.
7. **Optional framework adapter** — run `python manage.py check` and Django tests only when `manage.py`/Django configuration is detected. Do not fail a non-Django project because Django is absent.
8. **Container build and package-repository verification** — when CI fails during a Docker build, distinguish base-image freshness from APT repository trust. Refreshing the image (`docker pull`/`docker build --pull`) does not update Debian archive keys or alter repository transport. Reproduce the exact base-image digest, inspect its APT source configuration, and run the failing `apt-get update` path. If HTTP mirror/proxy inconsistency is indicated, use HTTPS repository URLs while retaining signature verification; never “fix” `NO_PUBKEY` with `trusted=yes`, `AllowInsecureRepositories`, or disabled authentication. Run the actual Dockerfile build far enough to exercise the failing layer, and report later build timeouts separately from package-manager failures. See `references/container-apt-signature-debugging.md`.

## Steps

### 1. Establish the target environment

```bash
cd /path/to/project
python3 --version
python3 -m pip --version  # or the project's uv/poetry/pipenv command
```

Use the intended interpreter explicitly (`.venv/bin/python`, `uv run`, `poetry run`, or `tox`). Never assume the shell's `python3` is the target runtime. Check `requires-python` and dependency markers in `pyproject.toml`/packaging metadata, and identify dependencies without a compatible release.

### 2. Compile project-owned code

Prefer a Python-based file walk so paths with spaces and excluded directories are handled safely:

```bash
.venv/bin/python -m compileall -q -f src package tests
```

Adapt the paths to the repository. Include tests unless they are intentionally unsupported. Compilation is necessary but not sufficient: it does not detect import-time or runtime incompatibilities.

### 3. Scan removed APIs and version-sensitive syntax

Use the linked deprecation reference plus AST-aware tools where possible. At minimum inspect imports/usages of removed stdlib modules (`imp`, `distutils`, `asyncore`, `asynchat`, `smtpd`, and version-specific removals), invalid escape sequences, literal identity comparisons, and APIs deprecated in the source-to-target version range. Report matches with file and line, then confirm whether they are project code or generated/vendor code.

### 4. Run project-defined checks

Discover commands from `pyproject.toml`, `tox.ini`, `noxfile.py`, Makefiles, CI config, and README. Run them in the target environment. Typical commands:

```bash
uv run pytest
uv run ruff check .
uv run mypy src
```

Do not install or enforce a new tool merely because it is common. A missing optional tool is a tooling gap, not automatically a migration failure.

### 5. Runtime smoke tests

Choose the smallest meaningful test for the project:

- CLI: `python -m package --help` or the declared console script
- Library: import public modules and execute a representative pure-Python operation
- API: create the app and call a health route with its test client
- Worker: import/configure the worker without connecting to production services
- Django: `python manage.py check`, selected tests, and health endpoint

Classify missing credentials, databases, queues, cloud services, and network access separately from code failures. Never label a run production-ready when tests were skipped due to the environment.

## Output Artifacts

Create a detailed `PYTHON_VERSION_VERIFICATION_REPORT.md` containing:

- project, source/target versions, interpreter path, date, and dependency tool
- detected project type and commands discovered/run
- PASS/FAIL/BLOCKED/SKIPPED result for every check
- file/line evidence for findings
- distinction between code incompatibilities, dependency incompatibilities, and environmental failures
- conclusion: `READY`, `READY WITH WARNINGS`, or `NOT READY`

Create `DEPLOYMENT_READY.txt` only when the evidence supports readiness; otherwise create a checklist that clearly says what remains blocked. Do not hard-code a successful deployment status into generated reports.

## Optional Django Adapter

When Django is detected, additionally run:

```bash
python manage.py check
python manage.py test --no-header -v2
```

Use `references/django-compatibility.md` for Django-specific version constraints. Django checks are supplemental; the generic compilation, dependency, test, and runtime checks still apply.

## Pitfalls

1. **Wrong interpreter:** print and record the exact executable and version; a target-version notebook display name is not proof that its kernel uses the target interpreter.
2. **Target dependency fallback:** resolve/install the dependency set under the target Python before judging compatibility. Prefer versions with wheels for the target runtime; distinguish source-build failures caused by missing compilers/system packages from package incompatibility, and do not use sudo as a workaround.
3. **Notebook kernel mismatch:** execute notebooks with the target environment and a registered kernel name, or explicitly pass the target kernel; verify the running kernel’s `sys.version` and `sys.executable` in notebook output.
4. **Shell portability:** avoid `source` inside subprocesses using `/bin/sh`; invoke the venv interpreter directly.
5. **False positives:** exclude virtualenvs, caches, generated files, and vendored third-party code.
6. **False readiness:** distinguish PASS from BLOCKED/SKIPPED and never infer compatibility from compilation alone.
7. **Dependency drift:** test from the lockfile when one exists; compare resolved versions between source and target runtimes.
8. **Environment coupling:** mock or isolate databases, queues, cloud APIs, and credentials; report unavailable services explicitly.
9. **Framework tunnel vision:** do not run Django commands or require endpoints for libraries, CLIs, notebooks, or workers.
10. **Insecure execution:** review shell commands and avoid interpolating untrusted paths; prefer `subprocess.run(..., shell=False)` in automation.

## Verification Checklist

- [ ] Exact target interpreter and version recorded
- [ ] Packaging metadata and lockfile compatibility reviewed
- [ ] Project-owned files compiled
- [ ] Removed/deprecated APIs scanned and classified
- [ ] Configured lint/type checks run or explained
- [ ] Test suite run, with skips and environmental blockers recorded
- [ ] Appropriate runtime smoke test exercised
- [ ] Django adapter run only when Django is detected
- [ ] Report conclusion reflects evidence; no fabricated readiness claim

## Support Files

- `references/python-version-deprecations.md` — version-specific removals and warnings
- `references/django-compatibility.md` — optional Django/Python compatibility matrix
- `scripts/verify_migration.py` — framework-agnostic baseline verifier with optional Django checks
