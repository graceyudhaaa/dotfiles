---
name: dependency-regression-debugging
description: "Use when dependency updates break runtime behavior."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [dependencies, lockfiles, regressions, cloud-runtime, path-contracts]
    related_skills: [systematic-debugging, project-reconnaissance, test-driven-development]
---

# Dependency Regression Debugging

Diagnose regressions introduced by package, lockfile, image, or SDK updates without confusing a stricter consumer with a newly malformed producer. Establish which runtime resolved the changed dependency, identify the owning boundary, and preserve a tested compatibility workaround only when it affects the failing runtime.

## When to use

Use when a job worked before a dependency update and now fails with validation, serialization, URI/path, transport, provider-client, or similar errors. Use for cloud pipelines especially when provider metadata appears valid but the runtime error contains a transformed value.

## Core rules

1. Do not patch repository code until the failing execution path is proven to reach it.
2. Compare resolved package versions before and after the suspect change; source diffs alone are insufficient.
3. A stricter client can expose a latent contract bug. Fix the producer/consumer boundary, not merely the final validator, when possible.
4. Treat external provider metadata and repository-generated values as separate evidence. Read live metadata read-only when authorized.
5. A dependency pin is an interim workaround, not a durable boundary fix. Verify that the affected runtime installs from the edited lockfile.
6. Never claim a cloud rerun succeeded without directly observing the authorized execution.

## Workflow

### 1. Establish the regression

Capture the exact error, full offending value, repository status, recent commits, and runtime identity. Record whether the job uses the repository lockfile, a separately built image, or an externally owned package/container.

Build a tight red-capable reproduction if possible. For path failures, reduce it to a pure join test that asserts the exact illegal sequence, not merely a generic successful download.

### 2. Compare dependency resolution

For uv projects, compare lockfiles across the last-known-good and failing commits. Inspect SDK, transport, filesystem, parser, and serialization packages first. Verify the currently installed versions separately; an old local virtualenv is not evidence for the deployed runtime.

Useful checks:

```bash
git show <good>:uv.lock > /tmp/uv-before.lock
git show <bad>:uv.lock > /tmp/uv-after.lock
uv lock --check
.venv/bin/python -c 'import boto3, botocore; print(boto3.__version__, botocore.__version__)'
```

### 3. Isolate boundary ownership

Search the repository for the error text, failing path, and API object involved. Trace the active entrypoint, not historical scripts. If live provider metadata has a canonical URI with one separator but the exception has two, the malformed value was introduced by a downstream join or downloader.

Do not add a helper to an unrelated repository path just to make the code appear defensive. If the failing downloader is external, identify its owner and its runtime packaging boundary.

### 4. Form and test hypotheses

Rank at least three falsifiable hypotheses:

- the provider stored malformed metadata;
- the repository or external downloader adds a separator incorrectly;
- the dependency update tightened validation of an existing malformed value;
- the failing runtime does not use the repository lockfile.

Test one variable at a time. For URI joins, the durable invariant is:

```python
f"{base.rstrip('/')}/{suffix.lstrip('/')}"
```

Add a focused regression test at the actual join boundary when that boundary is in the repository.

### 5. Choose the fix

Prefer, in order:

1. normalize at the producer/consumer join boundary;
2. repair the external downloader/package and release it;
3. temporarily pin the previously working client versions if the failing runtime is controlled by this repository and the pin is compatible with the dependency graph;
4. recreate provider resources only with explicit authorization, preservation planning, and read-back verification.

Never delete/recreate a feature group or other stateful cloud resource merely to bypass a path validation error without explicit authorization.

### 6. Verify

Run all applicable layers separately: package/version verification, lock consistency, focused regression tests, compile/type/lint checks, repository tests, and authorized cloud smoke/rerun if requested.

Report a compatibility pin as temporary and include exact versions. Keep the durable external boundary fix as follow-up work.

## Python 3.13 and uv migration checks

For a Python runtime migration, validate the complete environment boundary rather than only the manifest:

1. declare direct dependencies in `pyproject.toml`, regenerate and check `uv.lock`, and run commands through `uv run`;
2. verify the container's interpreter with `python --version` and its resolved environment with `uv sync --frozen`;
3. run Django/application import checks before the test suite, because removed stdlib modules such as `distutils` can fail during collection;
4. inspect upgraded clients for changed initialization behavior. For example, a Redis Cluster client may connect eagerly at import time and raise a cluster-specific exception that is not covered by the old exception base class;
5. when native wheels are unavailable on the new Python/image, identify build-time OS requirements from the actual compiler error (for example `pkg-config` for `mysqlclient`) and rebuild the image;
6. test with the service's real configuration matrix, including each `ALLOWED_SITES` value, and distinguish environment/setup failures from actual regressions.

Keep full-suite failures reproducible and classify stale mocks separately from runtime compatibility failures; do not silently exclude them from the delivery report.

### Container migration contract

For interpreter or package-manager migrations, add offline contract tests before changing implementation. Assert the declared Python version, lockfile usage, runtime Docker inheritance, absence of legacy `pip install`/`apt-get upgrade` patterns, and exclusion of the host `.venv` from the build context. Run the focused test red, make the smallest fix, then rerun it green.

Build every runtime image explicitly after the base image succeeds; do not rely on a wrapper script whose exit status can mask a failed child command. Harden build entrypoints with `set -euo pipefail`, use one locked base image, and include every repository runtime Dockerfile in the script. When a native extension fails, use the compiler output to add the missing OS build tool rather than loosening package constraints.

For application imports that require configuration, pass a documented non-production environment matrix to `uv run` during validation. Separate these results from network-backed service failures (such as unavailable MySQL or cloud credentials), and report both the passing scope and the blocked scope precisely.

## Reference

See `references/dependency-regression-and-path-contracts.md` for the reusable investigation sequence and cloud URI double-separator case pattern.

## Pitfalls

- A valid provider `ResolvedOutputS3Uri` does not prove every consumer joins it correctly.
- A successful local import does not prove the deployed image resolved the same package versions.
- Reverting a dependency may restore behavior while leaving the latent malformed input unfixed.
- A repository lockfile change cannot repair an externally built package unless that package actually installs from the lockfile.
- Configuration fields that cannot be updated in place are not permission to perform destructive recreation.
