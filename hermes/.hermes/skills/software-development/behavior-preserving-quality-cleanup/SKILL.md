---
name: behavior-preserving-quality-cleanup
description: "Use for lint/type cleanup with behavior audits."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [lint, typing, refactoring, regression-testing, code-review]
    related_skills: [requesting-code-review, test-driven-development, simplify-code]
---

# Behavior-Preserving Quality Cleanup

Use this skill when cleaning up Ruff, ty, mypy, formatting, imports, or similar
quality diagnostics in an existing repository where runtime behavior should be
preserved unless the user explicitly accepts a behavior change.

## Core rule

A clean lint/type result does not prove a mechanical refactor. Treat changed
null handling, defaults, exception classes, fallback values, error propagation,
output shapes, and tool/database/external-call semantics as behavioral changes.

## Removal-only decommissioning

When the requested change is to retire an obsolete integration, dependency, or
instrumentation path, do not infer that it should be replaced by the currently
preferred provider. First classify the request precisely as migration, deletion,
or disablement/non-use:

- If the user says “stop using,” “disable,” or “don’t use it,” remove active
  runtime imports, calls, registrations, and execution paths, but preserve the
  legacy module, config, dependency, and container-install artifacts unless the
  user separately asks to delete or uninstall them.
- If the user says “remove,” “delete,” or “uninstall” an artifact explicitly,
  cleanup of that artifact is in scope. Do not infer deletion from a request to
  stop runtime usage.
- If the user says a replacement provider/adapter is unnecessary, do not add a
  replacement adapter or migrate the old metrics/events. Preserve the active
  provider's existing bootstrap/configuration unless migration or repair is
  explicitly requested.
- Preserve surrounding business behavior, response shape, retry behavior,
  exception propagation, and unrelated metrics paths.
- Before editing, create a keep/remove matrix for call sites, imports, helper
  modules, dependencies, container install steps, deployment configuration, and
  tests. Search all of these locations, but distinguish active references from
  intentionally retained artifact references.
- Verify both halves of the scope: active application references are gone, and
  explicitly retained files have no diff. Repository-wide searches may still
  find retained legacy text and should not be treated as a failure by
  themselves.
- Add a regression test for the originally failing business path and focused
  tests for preserved no-op/error behavior; do not add assertions for a
  replacement adapter that the user did not request.

## Dependency scope changes

When a user asks to add a feature's dependencies, first inspect the project's dependency declarations rather than assuming the feature is absent. Distinguish among:

- main project dependencies, installed by the default project install;
- optional extras, installed only with `--extra <name>`; and
- dependency groups, which are development or workflow-only dependencies.

If the user explicitly asks for packages to be part of the project's dependencies, place the required packages in the main dependency list. If an existing optional extra is already used by Dockerfiles, CI, or documented commands, retain it for compatibility unless the user asks to remove it; duplicate package requirements across the main list and extra are acceptable when they preserve that interface. Regenerate the lockfile with the project's package manager, then verify both the source metadata and the locked package's unmarked dependency list. Run the focused tests and report lock, lint, and test results separately. Do not describe focused checks as proof that the full repository suite is green.

## Workflow

1. Establish scope and baseline
   - Confirm the active feature branch and clean/dirty state.
   - Read the project quality commands and relevant tests.
   - Run the declared Ruff and type-check commands separately; record exit codes
     and diagnostics independently from tests.

2. Make the smallest cleanup
   - Prefer annotations, import modernization, equivalent syntax, and removal of
     unused values.
   - Do not hide findings with broad ignores or claim a pass when diagnostics
     remain.
   - Keep credentials, tokens, connection strings, and external execution out
     of offline cleanup work.

3. Audit the diff semantically
   - Compare the cleanup diff with its parent commit, not only the final file.
   - Classify every non-trivial hunk as mechanical or behavioral.
   - Pay special attention to `None`, defaults, exception types, fallback output,
     error wrapping, and changes to database/model/tool behavior.
   - If the request requires strict behavior preservation, revert behavioral
     hunks while retaining type-safe mechanical changes.

4. Resolve intentional behavior changes explicitly
   - If a behavior change is useful but not mechanical, surface it to the user
     rather than silently presenting it as cleanup.
   - If the user keeps it, add focused regression tests for each accepted
     contract. Cover both successful behavior and relevant failure/no-op paths.
   - For deliberately invalid inputs in typed tests, use a narrow `Any` cast in
     the test fixture; do not weaken the production signature.

5. Verify in layers
   - Run focused regression tests first and capture their exact result.
   - Run the complete offline test suite, compilation, Ruff, and type checking.
   - Report ad-hoc/focused checks separately from canonical suite results.
   - For a fresh post-change behavioral probe, use a disposable OS-safe
     `tempfile.NamedTemporaryFile` with a `/tmp/hermes-verify-` prefix. Invoke
     it by absolute path; when the script lives outside the repository, insert
     the project root into `sys.path` before importing project modules. Exercise
     the changed normal, null/empty, timeout, and unexpected-exception paths as
     applicable, and remove the script in `finally` even when setup fails.
   - For configuration-backed refactors, validate through the repository's
     actual configuration loader in the target environment, not only with
     `tomllib`/raw-file assertions. Check both an environment-specific value and
     an inherited default value. TOML section nesting may differ from the
     loader's dotted-key view (for example, shared values under
     `[default.retraining]` can resolve as `retraining.<key>`), so do not infer
     runtime lookup paths from a guessed environment section.
   - Run `git diff --check`, inspect the final diff, and confirm the worktree and
     branch state before committing.
   - For modules that define pipelines, clients, jobs, or other externally-backed
     resources, add an import-side-effect regression probe: monkeypatch the
     external-call helpers to fail, import the module, and assert no calls occur.
     Assert that construction is exposed through an explicit builder/factory and
     that publish/start/execute calls remain behind the intended entry-point guard.
     Keep this probe separate from tests that exercise the builder, because a
     builder test can pass while a module import still performs network work.

6. Commit narrowly
   - Keep cleanup and newly accepted behavior coverage in separate commits when
     practical.
   - Never run AWS, Docker builds, staging smoke tests, or external services
     without explicit authorization.

## Review checklist

- [ ] Mechanical and behavioral hunks are classified.
- [ ] Intentional behavior changes are user-visible and covered by tests.
- [ ] Exception and `None` semantics are tested explicitly.
- [ ] Model/tool/database fallback paths have focused coverage.
- [ ] Ruff and type results are reported separately from tests.
- [ ] No secrets or external side effects were introduced.
- [ ] Final diff, branch, and worktree state were verified.

## Reference

See `references/semantic-change-checklist.md` for a compact hunk-audit and
regression-test checklist. See `references/disposable-verification-harness.md`
for the temporary focused-probe recipe.
