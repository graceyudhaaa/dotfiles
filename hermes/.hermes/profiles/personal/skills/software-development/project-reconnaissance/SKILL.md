---
name: project-reconnaissance
description: "Use when mapping an unfamiliar repository."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [repository, codebase, architecture, onboarding, reconnaissance, verification]
    related_skills: [codebase-inspection, systematic-debugging]
---

# Project Reconnaissance

Build a useful, evidence-backed mental model of an unfamiliar repository without making source changes. The deliverable is a concise project map: purpose, active execution paths, dependencies, configuration, deployment, tests, and risks/unknowns.

## When to use

Use when the user asks to learn, understand, map, orient to, or summarize a codebase/project, especially before later implementation work.

## Workflow

1. Establish repository state.
   - Confirm the requested path and repository root.
   - Run `git status --short --branch`, recent commits, and a tracked-file inventory.
   - Keep the working tree clean; distinguish environment-only changes from repository changes.

2. Inventory the project shape.
   - Identify root docs, manifests, lockfiles, CI/CD files, Dockerfiles, environment/config files, tests, scripts, notebooks, and generated/vendor/dependency directories.
   - Exclude `.git`, virtual environments, dependency trees, caches, build output, and generated artifacts from code metrics and source indexing.
   - Use AST/import/definition summaries for large Python/TypeScript/etc. trees before reading files individually.

3. Read high-signal sources first.
   - Read the README, project manifest, lockfile metadata, CI configuration, Dockerfile/container entrypoint, and runtime configuration.
   - Read actual entry points and orchestration next, then follow the main data/control flow through extraction, transformation, loading, storage, and external integrations.
   - Read representative tests and compare documented behavior with executable behavior.

4. Trace active versus historical paths.
   - Separate currently wired deployment paths from experiments, legacy scripts, examples, and stale documentation.
   - Identify branch/environment bindings and hardcoded production/staging values.
   - Note import-time side effects such as cloud API calls, pipeline creation, scheduling, or execution.

5. Verify instead of merely describing.
   - Run the repository-declared test command when the environment supports it.
   - Run a compile, type, lint, or static sanity check appropriate to the project.
   - If a test cannot be collected, report the exact excluded test and missing/invalid prerequisite; do not silently omit failures.
   - Use isolated metrics tools when useful. For pygount, prefer `uv tool run --from pygount pygount ...` or an existing executable rather than adding a project dependency just for metrics.

6. Present the result.
   - Start with a one-paragraph purpose statement.
   - Give a compact directory/architecture map and the primary runtime flow.
   - Summarize configuration/deployment and test results.
   - End with concrete risks, stale areas, or follow-up questions grounded in inspected files.
   - State whether source files changed.

## Implementation follow-through

When reconnaissance is immediately followed by a repository-change request, do not stop at notes or a plan. Treat documentation as supporting evidence, not implementation: identify the real artifact writer/configuration and CI entry points, add focused behavior/configuration tests before source edits when practical, implement the requested files on the feature branch, and verify the resulting diff and committed paths. Keep “configured” distinct from “executed”: static CI/YAML checks and offline tests do not prove Docker pushes, cloud upserts, pipeline starts, or staging/production runs. Report those external operations only when explicitly authorized and directly observed.

## Sparse targets and SageMaker ports

When the checked-out target is sparse but the requested implementation appears on another branch, recover evidence directly from Git before planning changes. Compare the target `HEAD` tree with candidate remote branches using `git ls-tree`, `git show <ref>:<path>`, and `git diff --stat`; do not conflate files visible on a remote branch with files present in the working tree. Treat the candidate as source material and inspect its entrypoint, package imports, tests, Dockerfile, CI, and pipeline wiring before reusing it.

For SageMaker migrations, compare the actual `PipelineSession`/processor-builder interface and trace every path contract: task filename, SageMaker command, `ProcessingInput.destination`, script default input path, Docker workdir, and downstream step input. Also verify step dependencies, tags, image/role/network configuration, and that pipeline definition generation is separate from explicit upsert/start/schedule actions. A module that imports cleanly can still be broken by a filename/path mismatch or import-time cloud side effect.

### Ad-hoc contract verification

When the normal test harness is unavailable, inconclusive, or needs a focused smoke check, create an OS-safe temporary script with `tempfile.NamedTemporaryFile(prefix="hermes-verify-", suffix=".py", delete=False)`. Run it from the repository using the project interpreter and injected fakes; assert the changed behavior directly (for SageMaker definitions: graph order/dependencies, task paths, input/output destinations, tags, and import-time side-effect safety). This is supplemental evidence, not a replacement for the canonical suite: report it explicitly as **ad-hoc verification**, include the exact command/exit code and PASS marker, and do not call it “suite green.” Execute the script and cleanup as separate commands so a cleanup policy block cannot prevent verification; remove it with `Path.unlink(missing_ok=True)` when possible and report the path if cleanup cannot be completed.

### HTTP endpoint curl smoke tests

When asked to write a curl test for an existing HTTP endpoint, first inspect the route declaration, representative application tests, request payloads, required headers, authentication classes, and the repository's script conventions. Write a reusable executable shell script rather than a single opaque command when the route has version/model parameters: test the supported matrix by default and allow `VERSION`/`MODEL_NAME` overrides for focused runs. Construct URLs from a configurable `BASE_URL`, include required non-secret headers such as site/tenant identifiers, and source bearer tokens or client credentials only from environment variables; never commit credentials or hardcode them into examples.

Verify the script with `bash -n` and `git diff --check`. When live service credentials or a safe target are not explicitly available, exercise the script against a local in-process HTTP stub and assert request-count/status behavior. Clearly label stub execution as **ad-hoc verification**; it proves the script's control flow and HTTP handling, not the deployed endpoint, model execution, authentication, or downstream integrations. For matrix tests, assert the expected number of `[PASS]` cases and clean any temporary verifier/server process before reporting results.

### Sparse-branch baseline imports

When Task 1 or an equivalent baseline-import task is explicitly scoped to source files, treat the source branch as a file-level donor, not as a complete implementation to merge wholesale:

1. Read the approved task/plan file list and distinguish baseline files from later pipeline behavior, tests, generated artifacts, notebooks, and unrelated root configuration.
2. Inspect the donor tree with `git ls-tree -r --name-only <ref>` and copy only the approved paths using an explicit path list (`git checkout <ref> -- <paths>`). Do not silently add files merely because they are present on the donor branch.
3. If the target is empty, compare imported files to the donor with `git diff --cached --quiet <ref> -- <paths>` before making documentation or package-initializer edits. Preserve donor source byte-for-byte unless the task authorizes a change.
4. Create only package `__init__.py` files needed for the requested import layout; do not import or repair later pipeline modules during a baseline task.
5. Treat absent donor files as absent: do not invent items such as version-marker files, secrets, or configuration artifacts that the source ref does not contain.
6. Update README guidance to describe what is executable now versus what is intentionally deferred. Never advertise a pipeline-definition/deployment command as available unless the checked-out entrypoint actually implements it; if documenting a future command, label it as future and state that the baseline has no AWS side effects.

Run `git status --short`, `git diff --cached --name-status`, and `git diff --check` immediately after staging. In shared or concurrent-agent workspaces, staging is a race boundary: keep an explicit allowlist of intended paths, inspect the index before adding, stage only those paths, then re-check the staged name-status immediately before committing and remove any unexpected paths with `git restore --staged -- <path>` (preserving their working-tree contents). After committing, verify the commit itself with `git diff-tree --no-commit-id --name-status -r HEAD`; do not trust an earlier status snapshot. Avoid `git add -A` in shared workspaces. If an allowed file also contains a sibling agent's edits, preserve the full working-tree file outside the repository, restore the baseline version, apply and stage only your hunk, then restore the preserved working-tree file; verify `git diff --cached` contains only your change and leave the sibling diff unstaged. Sparse repositories often lack a `.gitignore`; run compile checks before broad staging or stage explicit paths so `__pycache__` and other generated files cannot enter the commit. Keep whitespace changes out of a byte-preserving baseline import, but report donor whitespace findings separately from errors introduced by your work.

See `references/sparse-target-and-sagemaker-porting.md` for the reusable branch-recovery commands and SageMaker comparison checklist. See `references/sparse-baseline-import.md` for the exact donor-file, staging, byte-preservation, and offline-verification checklist.

## GitLab CI branch-policy and trigger changes

When modifying GitLab CI triggers or branch restrictions, inspect every existing job that represents the affected environment, including build jobs and reusable templates. Treat merge-request and branch pipelines separately: `CI_COMMIT_BRANCH` is available for branch pipelines but not merge-request pipelines, so a policy covering both should use a merge-request source-branch condition plus a guarded non-main branch condition. Use explicit terminal `when: never` rules so unmatched pipeline sources cannot expose a manual job accidentally.

For a new environment-specific trigger, extend the existing scheduler template and set only its environment/module variables (for example, `ENV`, `FEATURE`, and `PIPELINE_MODULE`); do not duplicate the template's command. Add an offline CI contract test before editing YAML. A standard-library test can extract top-level job blocks and assert job variables, runner tags, exact rule expressions, rule ordering, manual execution, and terminal fallbacks without requiring PyYAML, GitLab credentials, AWS credentials, or a live pipeline.

Validate the final YAML with an available parser, run the focused CI contract and target-feature tests, and run `git diff --check`. Run the broader suite separately and report unrelated pre-existing failures rather than weakening or expanding a CI-only change. Preserve unrelated working-tree edits. If a broad patch fails because repeated `rules:` blocks are ambiguous, reread the affected region and replace the enclosing job section with job-name context; do not retry the same ambiguous hunk.

## Container and dependency contract hardening


When Docker, CI, and dependency metadata must be hardened without Docker/AWS execution, add a focused static contract test first, observe RED, then implement the smallest change. Verify Docker copy paths, BuildKit secret mounts, absence of credential `ARG`/`ENV` layers and credential build args, and declared dev dependencies from repository files. Use `uv lock`/`uv lock --check`, compileall, structured config parsing, and offline tests. In shared worktrees, stage an explicit allowlist and verify staged names before committing. See `references/container-dependency-hardening.md` for the detailed recipe and temporary-probe pattern.

## Minimal offline seams for cloud-backed pipelines

When reconnaissance finds module-level cloud calls, recommend seams that make construction testable without AWS rather than trying to run the pipeline definition directly. For configuration, test the loader with temporary TOML files and reset module-global caches between cases. For extraction, move Redshift/S3/date/output work behind a callable that accepts injected readers, clock, and output directory. For classification, inject a fake LLM implementing the narrow response method and test parsing, batching, column contracts, and result cardinality. For SageMaker construction, separate a pure `build_pipeline(...)` function from `upsert()`, `start()`, and scheduling; mock `Pipeline`, `ProcessingStep`, `ProcessingInput`, `ProcessingOutput`, secret helpers, and `ProcessorBuilder` to assert names, paths, dependencies, and tags without contacting AWS.

Always trace the full path contract before declaring a port viable: repository task filename, `ProcessingStep.code`, `ProcessingInput.destination`, container workdir, loader fallback path, and downstream output/input paths. If two config loaders exist, identify which one each runtime imports and test both only when both are intentionally supported. A fake dependency cannot help if the module imports a concrete cloud client or missing symbol before the injection point; either move the import behind the seam or patch the module tree before import.

See `references/sagemaker-pipeline-recon-seam.md` for a concrete checklist and failure patterns. See `references/ad-hoc-contract-verification.md` for a reusable temporary-probe recipe.

## Dependency and uv discipline

Prefer the repository's declared toolchain. Do not use raw `pip install` into a PEP 668-managed interpreter. For a uv-managed repository:

```bash
uv sync --dev --no-install-project --frozen
.venv/bin/python -m pytest -q
```

The `--no-install-project` flag is important for repositories configured with `package-mode = false`; it installs the locked environment without trying to build the non-package project. If a dependency is genuinely missing and must be added, use the appropriate group, for example:

```bash
uv add --group dev <package>
```

Do not add a dependency merely to make an optional or legacy test pass without calling out the scope and repository impact.

## Reusable package scope and pre-existing work

When a reusable library change introduces a schema, method, or DTO that encodes one consuming project's domain, keep the library's transport and infrastructure API generic. Put the domain model and domain-specific convenience method in the consuming project; the reusable client should accept the generic representation (for example, a JSON-compatible mapping) and must not export the domain contract.

For a correction to an already-dirty checkout:

1. Snapshot `git status --short --branch` and inspect the existing diff before editing; preserve unrelated work rather than resetting or broadening the change.
2. Add a focused regression test that asserts the reusable module does not define or export the domain-specific types/methods.
3. Run that test first and confirm the expected failure, then remove the domain-specific library code and update only its tests/exports.
4. Re-run the focused suite, compile/import checks, and `git diff --check`. Treat failures in unrelated modules as separate pre-existing findings; do not silently fix or attribute them to the scoped change.

See `references/reusable-package-scope.md` for the domain-leakage checklist and a minimal regression-test pattern.

## Library replacement and no-root media evaluation

When assessing a replacement library for a runtime that renders media or otherwise produces a user-visible artifact, evaluate capability fidelity before implementation effort. Trace the current renderer from the public/queue contract through the canonical source repository, submodule or vendored checkout, worker entrypoint, image build, and deployment values. Keep the candidate behind the same external contract while comparing it with the current implementation.

1. Establish a deterministic fixture from checked-in assets and record a baseline: dimensions, FPS, duration/frame count, audio presence, codec/pixel format, output size, wall time, peak memory, and selected-frame hashes or pixel/perceptual differences.
2. Rank candidates by fit to the actual feature set (layers, timing, text/font rendering, masks, transitions, audio, caching, and encoding), not by popularity or a single API example. Separate direct high-level replacements, lower-level performance backends, custom frame-compositor fallbacks, and strategic cross-runtime options.
3. Check runtime compatibility before recommending a candidate. A library's current Python requirement, native dependency model, and API-generation changes may exclude it even if its media primitives look suitable.
4. Respect restricted hosts: use an isolated uv environment and user-space/bundled binaries for evaluation; do not require sudo or host package installation. Keep evaluation-only dependencies separate from production requirements until a candidate passes the comparison gates. Dependencies installed inside a Docker build are not evidence that the host needs sudo.
5. Preserve the production boundary during the spike. For a Celery/media worker, keep task name, queue, payload normalization, output format, upload path, result payloads, and cleanup behavior unchanged. Use mocks for external services and an offline fixture for renderer tests.
6. Treat a successful encode as insufficient. Require metadata validity, representative-frame comparison, audio verification, performance/resource measurement, and a clear rollback path before changing the production dependency, submodule pointer, CI image, or Helm resources.

For a reusable candidate matrix, no-root evaluation setup, and media-specific comparison checklist, see `references/video-renderer-library-evaluation.md`.

## Payload and catalog-value verification

When a repository exposes prediction, pricing, recommendation, or other data APIs with categorical payload fields, verify the accepted values from the runtime catalog rather than trusting README examples or mocked tests.

1. Trace the request path from URL routing through the serializer, executor, prediction wrapper, and the model/data lookup. Record whether fields are passed as display labels, canonical keys/slugs, or `{key, value}` objects; this can vary by API version and site/tenant.
2. Locate the authoritative nested catalog or generated field source used by the fields endpoint. For hierarchical fields, preserve the exact make → model → variant relationship and exact spelling/casing/punctuation of each key.
3. Cross-check the selected tuple against the actual model lookup data (for example, a pricing CSV or metadata index). A value present in a UI catalog is not sufficient if it is absent from the loaded model data.
4. Treat tests that patch executors and generic README/curl examples as schema/route examples, not proof that the real model accepts those categorical values. Call out discrepancies explicitly.
5. Prefer a reproducible fields/catalog query in the final guidance, and provide one exact tuple copied from the runtime catalog and lookup data. For v3-style serializers, show the required object shape and distinguish the canonical `key` from the human-readable `value`.

## Runtime archival paths in cloud-backed pipelines

When a pipeline exports artifacts into date-partitioned storage, keep the pipeline graph stable and compute the archival prefix inside the runtime task. The graph should pass only a stable output root (for example, `s3://bucket/models/`); the task should resolve the execution-time date and append the required granularity (`YYYY/MM`, `YYYY/MM/DD`, or another explicitly specified format). This lets one pipeline definition be upserted once while scheduled executions choose their runtime partition.

Use a test-first change when the required granularity changes:

1. Update the focused path expectation and the pipeline contract assertion first.
2. Run the focused tests and confirm they fail because the old formatter still emits the previous granularity.
3. Change only the runtime formatter, then rerun the focused and broader pipeline tests.
4. Search source and tests for stale format strings and day-level examples.
5. Keep deployment actions explicit and separate: `upsert_pipeline()` publishes the definition; scheduled-start code must not rebuild or upsert it.

Contract checks should assert both sides: the task owns date formatting, while pipeline code has no `strftime`, static execution date, or date-dependent S3 key construction. For a focused probe template and the stable-root/runtime-prefix examples, see `references/runtime-archival-pipeline-contracts.md`.

## Pitfalls

- A README can describe an older layout; prefer executable entry points and CI wiring when they disagree.
- A library with similar surface APIs may still differ in text rasterization, alpha blending, frame rounding, audio muxing, or resource usage; compare representative output before selecting it.
- A clean import or AST parse does not prove runtime correctness; cloud-backed modules may perform side effects during import.
- Environment names in CI do not guarantee that every job is environment-safe; inspect job scripts and hardcoded production/staging values.
- A full test run may fail during collection because of an undeclared optional dependency. Run the valid subset only after recording the exclusion and reason.
- Do not turn a one-off missing binary or credential into a permanent tool limitation; capture the working setup workaround instead.

## Supporting reference

See `references/uv-project-verification.md` for the reusable uv setup, metrics, and verification recipe discovered during repository reconnaissance.
