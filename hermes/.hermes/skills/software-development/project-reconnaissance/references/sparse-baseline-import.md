# Sparse-branch baseline import checklist

Use this when a target branch is intentionally sparse and an approved plan names a donor branch.

## Scope recovery

```bash
git status --short --branch
git ls-tree -r --name-only HEAD
git ls-tree -r --name-only <donor-ref>
git diff --stat HEAD <donor-ref>
```

Read the approved plan before copying. Build an explicit donor path list. Do not merge the donor branch wholesale: later pipeline behavior, tests, notebooks, unrelated root files, and generated artifacts may be deliberately out of scope.

## Byte-preserving import

```bash
git checkout <donor-ref> -- pyproject.toml uv.lock Dockerfile.sagemaker .gitlab-ci.yml config main.py playstore_review
git diff --cached --quiet <donor-ref> -- pyproject.toml uv.lock Dockerfile.sagemaker .gitlab-ci.yml config main.py playstore_review
```

The comparison should occur before README edits and before adding newly created package initializers. If a requested donor path does not exist, leave it absent rather than inventing a replacement. Scan configuration and CI for actual secret values; references to protected runtime/CI variables are not secret values.

## Baseline-only package layout

Create only the `__init__.py` files explicitly required to make the requested package layout importable. Do not import or fix later pipeline modules during a baseline task. README commands must match the checked-out entrypoint: label future definition/deployment commands as future if the CLI is not implemented yet, and state that local/offline checks do not execute AWS work.

## Verification and staging hygiene

Run the narrow checks requested by the task, for example:

```bash
python3 -m compileall playstore_review pipelines main.py
uv lock --check
uv build --wheel --out-dir /tmp/<project>-dist
```

`compileall` creates `__pycache__`; sparse targets often lack a `.gitignore`, so inspect generated files before staging and stage explicit intended paths. Then inspect:

```bash
git status --short
git diff --cached --name-status
git diff --cached --check
```

Do not normalize whitespace in donor files when the task requires a source-preserving import. Report donor whitespace separately from changes introduced by the migration. Commit only the approved paths with the exact requested message.

For a focused package-initializer probe stored under `/tmp`, invoke it with the repository on `PYTHONPATH` because Python otherwise places `/tmp` rather than the repository on `sys.path`:

```bash
PYTHONPATH="$PWD" python3 /tmp/hermes-verify-<suffix>.py
```
