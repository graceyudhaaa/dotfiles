# uv project verification recipe

Use this reference when a repository uses uv and its `pyproject.toml` is configured with `package-mode = false` or otherwise should not be installed as an editable project during reconnaissance.

## Setup without changing project metadata

```bash
uv sync --dev --no-install-project --frozen
```

This installs the locked runtime and dev dependencies into the project environment without asking the Poetry backend to build the repository itself. It is preferable to raw pip installation in PEP 668 environments.

Run tests directly through the environment:

```bash
.venv/bin/python -m pytest -q
```

If an optional/legacy test fails during collection because its dependency is not declared, rerun the valid suite with an explicit ignore and report both results, for example:

```bash
.venv/bin/python -m pytest -q --ignore=tests/test_optional_legacy.py
```

Do not silently install the missing dependency solely to make the reconnaissance result look green. If the dependency should become part of the project, add it to the correct group with:

```bash
uv add --group dev <package>
```

## Standalone code metrics

Use an isolated tool environment so metrics tooling does not become a project dependency:

```bash
uv tool run --from pygount pygount \
  --format=summary \
  --folders-to-skip='.git,node_modules,venv,.venv,__pycache__,.cache,dist,build,.tox,.eggs,.mypy_cache' \
  .
```

Always exclude dependency/build directories. Pair metrics with tracked-file counts, AST summaries, and targeted reads; LOC alone does not identify active architecture.

## Verification checklist

- Check `git status --short --branch` before and after.
- Run tests and record pass count plus collection exclusions.
- Run `python -m compileall -q` over source and tests when applicable.
- State explicitly whether tracked files changed; uv environment changes are not source changes.
