---
name: integration-contract-hardening
description: "Use when hardening integration contracts with offline tests."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [testing, tdd, contracts, integrations, batch-processing, security, offline-verification]
    related_skills: [test-driven-development, systematic-debugging, branch-safe-multi-agent-development, project-reconnaissance]
---

# Integration Contract Hardening

## Purpose

Make boundary behavior explicit and safe when a data-processing task, CLI, model client, or pipeline step has drifted from its producer/consumer contract. This skill covers default-column mismatches, batch response alignment, result-shape validation, and filename/path safety without requiring cloud or network calls.

## Trigger

Use when a bug report or review identifies any of the following:

- A producer emits one column/path/shape while a consumer defaults to another.
- A batch API response is mapped back to rows and could be short, oversized, malformed, or misordered.
- A CLI accepts filenames or artifact names supplied by configuration or users.
- Tests need to prove integration behavior with a fake LLM, HTTP client, storage adapter, or other narrow seam.
- A delegated agent claims a contract fix and the parent must independently verify it.

## Core rule

Treat the boundary as a contract, not an implementation detail. Write a focused failing test for each contract clause before production changes, observe the expected RED failure, implement the smallest fix, then verify the focused and relevant offline suites.

For cross-repository event contracts, see `references/cross-repository-polaris-contract-recipe.md` for catalog reconciliation, shared DTO/client changes, lazy-import isolation, sibling-checkout dry-runs, and deployment-readiness boundaries. For an explicitly authorized, single-message live payload-size probe, use `references/live-polaris-payload-smoke.md`; measure the exact client-serialized HTTP body and report endpoint acceptance separately from consumer processing. See `references/domain-contract-ownership.md` for keeping project-specific DTOs at the consumer edge while preserving a generic shared transport client.

## Cross-repository event-contract hardening

When a producer pipeline and shared transport library change together:

1. Inspect the authoritative catalog/schema before inventing keys or combinations. Assert every emitted key is catalog membership-safe; model per-category no-state entries explicitly and skip unsupported Cartesian combinations.
2. Keep producer payload construction pure and side-effect-free. Add a shared DTO for the exact root envelope and a dedicated client method that validates/serializes it, while preserving generic-client compatibility.
3. Retry only transient server failures with a bounded policy; test retry count and backoff, and keep validation/authentication/rate-limit failures non-retryable unless the external contract says otherwise.
4. Prevent lightweight client imports from eagerly loading unrelated optional integrations. Use lazy package exports or narrow call-site imports and verify importability in a minimal environment.
5. Run a sibling-source dry-run with real fixtures and no network. If Ty cannot resolve packages through the wrapper, use a disposable `/tmp` virtualenv with the relevant dependencies and report the type-check result separately.
6. Check ignore rules for review fixtures. Narrowly unignore intended CSV fixtures instead of broadening the data tree.
7. Separate local contract confidence from deployment readiness. If an input is optional locally but not mounted by orchestration, document the missing production wiring and do not claim staging readiness.

## Standalone job scripts in simple-pipeline repositories

Some repositories run each job file directly from its own directory and do not ship a project-specific Docker image. Treat this as an execution contract, not a packaging preference:

1. Before adding imports, determine how the job is invoked in the real runtime. If the script must run as `python job.py` from `pipelines/**/jobs`, do not import through the repository package root (for example, `from pipelines...`) and do not import sibling helpers whose resolution depends on the repository root being on `PYTHONPATH`.
2. Keep the pure helpers needed by that job in the executable script itself, or use an explicitly supported standalone-loading mechanism. Do not solve direct-execution failures by adding a package import that only works under pytest or from the repository root.
3. Keep optional/shared-library imports lazy when the standalone job can be inspected or invoked without publishing. Import transport clients inside the publishing function, after CLI parsing and local payload construction are available.
4. Separate the standalone-job constraint from dependency availability: a shared library may still need to be packaged in the processing image, but the job must not require an uninstalled Sherlock package merely to load or show `--help`.
5. Verify from the job directory, not only through the test runner: run `python job.py --help` (or the smallest safe CLI path), load the file directly with `importlib.util`, and scan the job directory for prohibited package-root/sibling-helper imports. Add a regression test for direct file loading when the job is part of a contract change.
6. A package marker such as `__init__.py` does not prove standalone execution. Test the actual invocation path and document any required runtime dependency separately from import-path behavior.

See `references/standalone-simple-pipeline-jobs.md` for the Sherlock-style execution checklist and evidence pattern.

### Python native-extension build failures in slim containers

When a Python dependency falls back to a source build inside a Debian/Ubuntu slim image, treat the failure as a system-package contract problem until proven otherwise:

1. Read the complete pip error and identify whether it failed while resolving build metadata, compiling, linking, or exporting the final image. A message such as `Can not find valid pkg-config name` means the package's discovery tool is missing; do not immediately hardcode compiler flags.
2. Compare the failing Dockerfile with a working sibling image and inspect its APT package list. For `mysqlclient`, the source build needs both the MySQL development package (for headers/libraries) and `pkg-config` (for discovery); `default-libmysqlclient-dev` alone is insufficient.
3. Add the smallest missing build dependency to the image and write a focused contract test that reads the Dockerfile and asserts the required package declarations. Run it RED before the Dockerfile edit and GREEN afterward.
4. Reproduce with the real Dockerfile using `docker build --pull --progress=plain`. Distinguish a successful `mysqlclient` wheel build from a later image-export timeout; only a zero exit code proves the build completed.
5. Verify the compiled runtime artifact without starting the application or contacting external services:

   ```bash
   docker run --rm --entrypoint python <image> \\
     -c 'import MySQLdb; print(MySQLdb.version_info)'
   ```

6. Keep evidence separate: focused contract tests, lint/type checks, Docker build output, runtime smoke tests, and application-suite failures. A temporary probe is **ad-hoc verification**, not a green canonical suite. Do not push an image or trigger deployment as part of local diagnosis.

See `references/container-python-native-builds.md` for the mysqlclient/pkg-config evidence pattern, timeout handling, and safe temporary-probe recipe.

## Multi-source SQL Trial and Stage-Count Diagnostics

When validating a migration from regular tables to Spectrum/Iceberg across multiple platforms, keep the production extractor unchanged if the task is scoped to trial SQL or a notebook. Build a standalone harness that materializes each external source into a session-scoped temporary table, preserving an explicit `platform` column, and execute all setup, intermediate stages, diagnostics, and final reads on the same database connection.

Trace platform counts through every stage: source rows, active users, ranked events, previous-event aggregation, and final output. A count showing all platforms before the final stage does not prove they survive `HAVING COUNT(previous_item) >= N`; that condition requires enough qualifying history per platform/user. Also remove or qualify global display limits: an unordered `LIMIT 10` can make a correct multi-platform result appear Android-only. Prefer deterministic `ORDER BY platform, user_id`, or report balanced per-platform counts.

For notebook trials, use external credential resolution rather than hardcoded secrets, keep the connection open while temporary tables exist, expose history-window and minimum-history settings as clearly labeled test parameters, print stage-level platform counts, and close the connection explicitly. Treat execution against a live warehouse as separate external verification from JSON/Python compilation or offline SQL-shape checks.

See `references/spectrum-sql-trial-notebook.md` for the reusable staged-query and notebook recipe.

## HTTP 5xx observability boundary hardening

When an endpoint returns a generic 5xx after one or more downstream calls, harden observability as an offline contract rather than guessing the exception from aggregate latency:

1. Correlate the request using both provider-native and W3C trace identifiers, then inspect the exact trace before changing timeout settings.
2. Add a RED test for the generic exception path that requires `logger.exception` traceback preservation and asserts no request/response payload leakage.
3. Add safe lifecycle metadata: endpoint, bounded scalar identifiers, item counts, status, outcome, and monotonic duration. Tag the active Datadog span when available; use a no-op seam for agent-free tests.
4. Add a narrow child span only at the business boundary not already covered by `ddtrace-run` auto-instrumentation. Test success, timeout/transport, malformed response, and non-2xx outcomes with a fake tracer.
5. Replace `print` statements and full-body logs throughout the investigated path, including downstream response/error handlers. Preserve exception tracebacks with `logger.exception` or `exc_info=True`.
6. Verify that the container still launches through `ddtrace-run`; do not redundantly patch Flask/requests/boto3 or upgrade the runtime solely because a newer tracing guide targets a different Python version.

See `references/http-5xx-observability-hardening.md` for the validated evidence sequence, fake-tracer assertions, safe-field checklist, and handoff boundaries.

## Workflow

### 1. Map the contract before editing

Identify the producer, consumer, defaults, explicit override points, and the exact data flow. For batch processing, write down:

- input row count and batch size;
- response container type;
- expected response count per batch;
- result element shape;
- row-to-result alignment rule;
- behavior for invalid responses.

For filenames, distinguish a path *name* from a filesystem *root*. Names should normally be relative to the caller-provided root; nested relative names may be valid, but absolute paths and traversal outside the root are not.

Check existing tests and repository conventions before choosing exception types or messages. Do not broaden the change into unrelated pipeline/configuration files.

### 2. Build a credential-free local harness before vertical RED tests

For legacy Python/Pipenv services, establish the local test environment before changing integration code. Run the repository's pinned interpreter/dependency setup from the lockfile, then add `tests/conftest.py` defaults before application imports: disable AWS metadata lookup, use test-only placeholder tokens, point downstream URLs at loopback, and disable Datadog network export. Add an environment smoke test first and observe the expected RED failure before adding the fixture; rerun it GREEN afterward. Use `local-env.example` for placeholders only and document exact setup commands in `README.md`.

Keep unit tests offline: monkeypatch HTTP, AWS, Elasticsearch, Hermes, image-index, and Datadog seams; do not require live credentials or an agent. Never recommend `export $(cat ...)` for secrets, commit token-bearing env files, or silently substitute an incompatible Python interpreter. If a live `/predict` test is useful, make it a separately authorized integration task rather than part of the default suite.

### 3. Build vertical RED tests with fakes

Use one behavior per test and test real parsing/mapping code around a narrow fake dependency. Keep AWS, network, and real model calls out of the loop.

Add focused tests for:

1. **Defaults:** the no-argument path uses the producer's actual column/name.
2. **Explicit overrides:** a caller can intentionally use a different valid column/name.
3. **Safe positive paths:** nested relative discovery still works.
4. **Path rejection:** absolute paths and `..` traversal are rejected for every user-controlled filename parameter.
5. **Batch cardinality:** short and oversized response lists fail before positional mapping.
6. **Response shape:** a non-list response and malformed list elements fail clearly.
7. **Happy-path alignment:** a valid response list preserves row count and order.

Run only the new focused tests first. A correct RED run fails because the contract is missing or violated, not because of an import typo or fixture error. If a test passes immediately, revise it until it demonstrates the uncovered behavior.

### 3. Implement the smallest boundary fix

Prefer a small validation helper or guard at the boundary. Validate response type, count, and each element before using `zip()`, positional assignment, or concatenation. Never let `zip()` silently discard rows when cardinality is part of the contract.

For paths, reject absolute names and any normalized path that escapes the approved root. Preserve safe nested relative names and explicit valid overrides. Keep error messages actionable by naming the offending parameter and required constraint.

Do not add retries, schema systems, new dependencies, or cloud behavior unless the tests and task require them.

### 3a. Migrate an external model/provider without breaking the contract

When replacing a cloud/model provider, inspect the reference implementation for model name, generation settings, credential secret shape, request method, and response extraction before selecting an SDK. Preserve the consumer-facing adapter contract first; the provider-specific client belongs behind that seam.

- Keep SDK imports, client construction, secret retrieval, and network calls lazy so imports and offline tests remain side-effect free.
- Add dependency changes through the project lock workflow. If the reference SDK conflicts with an existing transitive constraint, do not force incompatible pins; use the provider's compatible modern SDK and adapt its request API.
- Prefer environment-injected non-secret settings such as model name, secret name, and secret region. Resolve credentials from an explicit API-key environment variable first, then the configured secret manager loader; never log or copy the key.
- Inject a model/client factory and secret loader for focused tests. Verify the exact model, prompt/content, generation configuration, and response text extraction with fakes, without making cloud calls.
- Preserve batch behavior, response cardinality checks, raw artifacts, and useful exception propagation. A provider migration is not permission to change unrelated classification semantics.

See `references/batch-and-path-contract-recipe.md` for the concrete fake-client cases, provider-migration notes, and temporary-probe pattern.

### 4. Verify GREEN and regressions

Run, in order:

```bash
# focused contract tests
uv run --frozen pytest -q <focused-test-files>

# relevant offline suite
uv run --frozen pytest -q tests

# syntax/import sanity
uv run --frozen python -m compileall -q <source-dirs> <test-dirs>
```

If the canonical harness is unavailable or a narrower smoke check is useful, create an OS-safe temporary probe with a `hermes-verify-` prefix, inject fakes, assert the changed behavior directly, execute it, and clean it up. Report that result as **ad-hoc verification**, never as “suite green.” Include the exact command, exit code, PASS marker, and cleanup status.

### 5. Review and commit safely

In a shared or delegated worktree:

- inspect status before editing;
- keep the allowlist of changed files explicit;
- stage only those paths, never `git add -A`;
- run `git diff --cached --check` and inspect staged names;
- after committing, verify the commit with `git show --stat` and `git diff-tree`;
- report unrelated concurrent edits separately rather than staging them.

### 6. Report evidence precisely

Separate canonical tests, ad-hoc probes, compile checks, and external/cloud execution. Do not claim a suite is green based only on a temporary script. Include failures or warnings that materially affect confidence.

## Common pitfalls

- Changing a consumer default without testing the producer's emitted contract.
- Testing only a short response and forgetting oversized responses.
- Validating list length after `zip()` has already dropped data.
- Checking `".." in name` as the only path rule without handling absolute paths and normalized escapes.
- Replacing the real processor with a mock so parsing and row alignment are never exercised.
- Calling a cloud-backed client in a unit test when a narrow fake method is sufficient.
- Staging another agent's edits, lockfile churn, caches, plans, or temporary probes.
- Calling an ad-hoc PASS a canonical suite result.

## Completion checklist

- [ ] Producer/consumer defaults and override points are documented by tests.
- [ ] New tests were observed failing for the expected reason.
- [ ] Short, oversized, non-list, and malformed batch responses are covered.
- [ ] Absolute and traversal paths are rejected while nested safe paths work.
- [ ] Fake dependencies are used; no cloud/network call is needed.
- [ ] Focused tests, relevant offline tests, and compile/import checks ran.
- [ ] Ad-hoc evidence, if used, is labeled accurately.
- [ ] Only intended files are staged and the commit is independently verified.

## Supporting reference

See `references/batch-and-path-contract-recipe.md` for the concrete fake-client cases and temporary-probe pattern that motivated this skill.

For daily current-versus-previous snapshot publishers, use `references/daily-snapshot-diff-standalone-publisher.md`. It covers stable identity normalization, binary or count-backed positive/negative transitions, catalog-safe mutation semantics, date-derived S3 object selection from a stable prefix, explicit historical inputs, lazy transport imports, and offline verification. When producer columns are counts, normalize `0` versus `>0`; do not impose binary-only validation without checking the actual upstream schema.
