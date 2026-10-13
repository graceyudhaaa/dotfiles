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

For comparing a PRD or acceptance criteria with a repository's current capability, use `references/prd-repository-capability-mapping.md`: build a requirement-to-evidence matrix, distinguish signal capture from model use and serving, and separate code evidence from deployed-state evidence.

## Implementation follow-through

When executing a saved plan against a repository, reconcile it with the live checkout before carrying out steps: inspect the repository root, branch, status, HEAD/history, and relevant source/tests; identify plan tasks already implemented and verify them rather than repeating them. Do not rely on a plan's historical baseline commit. Follow the repository's actual branch convention, use only the real issue key, and ask before creating a branch if the key or agreed no-ticket convention is unknown. If the user corrects the target repository, treat that correction as authoritative: stop work in the wrong checkout, snapshot its state, revert only changes introduced for this task, and restore the pre-task branch before verifying the exact target repository, remote, and branch. Never port a fix from a similarly named repository without tracing the reported error in the requested codebase. If a step requires deployed/staging evidence or authorization, do not substitute local code inspection for that evidence or make a speculative runtime change; report the concrete gate and continue only with independently verifiable work.

When reconnaissance is immediately followed by a repository-change request, do not stop at notes or a plan. Treat documentation as supporting evidence, not implementation: identify the real artifact writer/configuration and CI entry points, add focused behavior/configuration tests before source edits when practical, implement the requested files on the feature branch, and verify the resulting diff and committed paths. Keep “configured” distinct from “executed”: static CI/YAML checks and offline tests do not prove Docker pushes, cloud upserts, pipeline starts, or staging/production runs. Report those external operations only when explicitly authorized and directly observed.

For executing a multi-step saved plan without leaving partial work, use `references/plan-execution-checkpoints.md`.

An explicit `/plan` invocation remains plan-only. If the user adds a concrete symptom after a plan is saved, inspect the relevant source/config and update that plan in place. Record verified facts separately from unconfirmed causes; do not edit application code in plan mode.

## Sparse targets and SageMaker ports

When the checked-out target is sparse but the requested implementation appears on another branch, recover evidence directly from Git before planning changes. Compare the target `HEAD` tree with candidate remote branches using `git ls-tree`, `git show <ref>:<path>`, and `git diff --stat`; do not conflate files visible on a remote branch with files present in the working tree. Treat the candidate as source material and inspect its entrypoint, package imports, tests, Dockerfile, CI, and pipeline wiring before reusing it.

For SageMaker migrations, compare the actual `PipelineSession`/processor-builder interface and trace every path contract: task filename, SageMaker command, `ProcessingInput.destination`, script default input path, Docker workdir, and downstream step input. Also verify step dependencies, tags, image/role/network configuration, and that pipeline definition generation is separate from explicit upsert/start/schedule actions. A module that imports cleanly can still be broken by a filename/path mismatch or import-time cloud side effect.

When converting a SageMaker `TrainingStep` to a `ProcessingStep`, treat it as an artifact-contract migration, not merely a job-class substitution. `ProcessingStep` does not expose `ModelArtifacts.S3ModelArtifacts` or automatically create `model.tar.gz`; define a named `ProcessingOutput`, update downstream inputs to `ProcessingOutputConfig.Outputs[...].S3Output.S3Uri`, and make checkpoint/manifest paths relative to the mounted output root. Preserve the step name, graph order, `depends_on`, run-key/checkpoint semantics, image/role/VPC settings, and existing upstream artifact sources. Test the rendered definition offline with mocked `Pipeline`, `ProcessorBuilder`, and step classes before any upsert.

For training metrics sidecars, verify the archive boundary explicitly: files written below `/opt/ml/model` are normally packed into SageMaker's `model.tar.gz`, not uploaded as sibling objects beside the archive. If a downstream ProcessingStep needs the sidecar, consume an existing model-extraction `ProcessingOutput` or add an explicit extraction/materialization step, then locate the file relative to that mounted output (including date/version subdirectories) rather than constructing an assumed sibling S3 URI. Add a test for the actual extracted-directory contract and assert the registration step depends on both the artifact producer and any required post-processing step.

When a requested feature depends on an installed library under `.venv/site-packages`, treat that path as runtime evidence, not a source change. Inspect the dependency declaration, container/image installation path, and public import/signature separately; a local import check does not prove the SageMaker image has the same feature. Keep domain-specific registration orchestration in the consuming repository and pass generic JSON-compatible metrics/artifact references to the reusable client.

Do not claim that Processing prevents a native training segfault. The launcher still reports the child process exit code, so an exit 139 after a success print remains a failed job. Diagnose native lifecycle issues separately (PyArrow S3 finalization, DataLoader workers, PyTorch/OpenMP teardown, and image ABI/version skew); prefer explicit resource ownership and validated outputs over changing job type as a workaround. For instance selection, distinguish regional offering from SageMaker Processing eligibility and account quota: check the EC2 offering with the EC2 name (`c5.2xlarge`, not `ml.c5.2xlarge`), inspect the SageMaker quota/account limit with the SageMaker name (`ml.c5.2xlarge`) and quota code, then run an explicitly approved bounded STG smoke job. See `references/sagemaker-processing-migration.md` for the output/path contract and verification matrix.

### Processing migration implementation traps

A `ScriptProcessor.run(code=...)` upload normally transfers the script, not the repository package beside it. If the custom image already contains the package under its workdir, make the entrypoint import/run the baked-in module (for example, `runpy.run_module("gandalf.train", run_name="__main__")`) instead of resolving `gandalf/train.py` relative to the uploaded script. Test this contract statically before a cloud run.

Treat the Processing model output as a directory contract, not a TrainingJob archive contract. Write checkpoints/manifests below the named `ProcessingOutput` root, store portable filenames in manifests rather than container-absolute paths, and update every downstream consumer to accept a raw output directory as well as legacy archives if backward compatibility is required. Add a regression test that exercises the downstream export from a directory containing the checkpoint and manifest; a pipeline-definition assertion alone will not catch archive-vs-directory assumptions.

Keep the verification layers explicit: focused tests for changed behavior, retraining/pipeline suite, Ruff on changed files, type checking, lock/compile/diff checks, and separate read-only AWS offering/quota probes. Broad repository lint may contain unrelated pre-existing failures; report those separately instead of weakening a scoped change. Never equate successful definition rendering or quota availability with a successful STG execution; cloud upsert/start remains an explicit authorization gate.

### Ad-hoc contract verification

When the normal test harness is unavailable, inconclusive, or needs a focused smoke check, create an OS-safe temporary script with `tempfile.NamedTemporaryFile(prefix="hermes-verify-", suffix=".py", delete=False)`. Run it from the repository using the project interpreter and injected fakes; assert the changed behavior directly (for SageMaker definitions: graph order/dependencies, task paths, input/output destinations, tags, and import-time side-effect safety). This is supplemental evidence, not a replacement for the canonical suite: report it explicitly as **ad-hoc verification**, include the exact command/exit code and PASS marker, and do not call it “suite green.” Execute the script and cleanup as separate commands so a cleanup policy block cannot prevent verification; remove it with `Path.unlink(missing_ok=True)` when possible and report the path if cleanup cannot be completed.

### HTTP endpoint curl smoke tests

When asked to write a curl test for an existing HTTP endpoint, first inspect the route declaration, representative application tests, request payloads, required headers, authentication classes, and the repository's script conventions. Write a reusable executable shell script rather than a single opaque command when the route has version/model parameters: test the supported matrix by default and allow `VERSION`/`MODEL_NAME` overrides for focused runs. Construct URLs from a configurable `BASE_URL`, include required non-secret headers such as site/tenant identifiers, and source bearer tokens or client credentials only from environment variables; never commit credentials or hardcode them into examples.

Verify the script with `bash -n` and `git diff --check`. When live service credentials or a safe target are not explicitly available, exercise the script against a local in-process HTTP stub and assert request-count/status behavior. Clearly label stub execution as **ad-hoc verification**; it proves the script's control flow and HTTP handling, not the deployed endpoint, model execution, authentication, or downstream integrations. For matrix tests, assert the expected number of `[PASS]` cases and clean any temporary verifier/server process before reporting results.

### Bounded authenticated staging load checks

When a user explicitly authorizes live STG load validation, first look up prior conversation and project-vault evidence for the endpoint, method, approved profile, required headers, and credential retrieval method; inspect the live route/config as well. Reuse an already documented target and bounded profile instead of asking the user to repeat them. Distinguish dated historical results from current live evidence. Ask only if evidence is genuinely conflicting or a required decision/credential cannot be resolved; do not guess credentials. A conservative profile is 10 concurrent workers for 60 seconds. Choose a safe, read-only endpoint, send required non-secret tenant/site headers, and resolve client credentials from the approved password store or environment without printing, persisting, or interpolating them into source files. If the request uses `${pass ENTRY}` notation, resolve the named password-store entry in process memory; do not treat the placeholder as literal shell interpolation. Prefer process-memory variables and suppress arbitrary response bodies.

Before a credentialed request, trace the secret end to end: edge authentication, forwarded headers, backend success/error logs, and telemetry. An edge proxy redacting its own logs is insufficient if it forwards the secret and the backend logs raw request headers. If source or telemetry inspection shows a credential may be persisted downstream, stop before sending it; explain the exposure and wait for verified remediation or the user's informed acceptance. Start with a bounded unauthenticated health/version probe where possible, and do not assume live routes/version match the local checkout. See `references/secret-bearing-http-smoke-tests.md` for the security preflight and safe execution pattern.

Run a baseline smoke request before the load loop; if an unauthenticated health route works, do not add unnecessary credentials. Collect total requests, status distribution, transport errors, and latency percentiles, and set per-request timeouts. After the run, correlate the exact UTC interval with APM/log telemetry. Separate gateway availability evidence from application authentication, forwarding, and downstream behavior: a health endpoint can return 200 without exercising those contracts. Missing spans/logs are an observability gap, not proof that the application received or did not receive requests. Report outliers and missing telemetry rather than converting a successful bounded probe into a general capacity or production-readiness claim. Remove temporary load-test artifacts after execution. See `references/authenticated-staging-load-checks.md` for the reusable execution and evidence checklist.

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

### Production-versus-staging artifact drift

When an environment fails but staging succeeds, compare the exact dated artifacts and persisted state before attributing the difference to code. Resolve each environment's effective bucket/prefix from configuration; a `*-stg` pipeline can write under a `dev` prefix. Use read-only metadata checks, download only the exact snapshots needed, and compare headers, row counts, key-column presence, and relevant types without printing sensitive rows. Pass the downloaded production pair to the same pure helper used by the failing step and reproduce the exact exception. Check prior snapshots/checkpoints separately: a missing baseline can activate a full refresh, so a null guard may cause a large external replay. Correlate pipeline execution IDs and definition versions, but do not infer causality from version numbers without comparing the actual definitions/artifact references. See `references/cloud-artifact-drift.md` for the privacy-safe checklist and reproduction pattern.

## Container and dependency contract hardening


When Docker, CI, and dependency metadata must be hardened without Docker/AWS execution, add a focused static contract test first, observe RED, then implement the smallest change. Verify Docker copy paths, BuildKit secret mounts, absence of credential `ARG`/`ENV` layers and credential build args, and declared dev dependencies from repository files. Use `uv lock`/`uv lock --check`, compileall, structured config parsing, and offline tests. In shared worktrees, stage an explicit allowlist and verify staged names before committing. See `references/container-dependency-hardening.md` for the detailed recipe and temporary-probe pattern.

## Minimal offline seams for cloud-backed pipelines

When reconnaissance finds module-level cloud calls, recommend seams that make construction testable without AWS rather than trying to run the pipeline definition directly. For configuration, test the loader with temporary TOML files and reset module-global caches between cases. For extraction, move Redshift/S3/date/output work behind a callable that accepts injected readers, clock, and output directory. For classification, inject a fake LLM implementing the narrow response method and test parsing, batching, column contracts, and result cardinality. For SageMaker construction, separate a pure `build_pipeline(...)` function from `upsert()`, `start()`, and scheduling; mock `Pipeline`, `ProcessingStep`, `ProcessingInput`, `ProcessingOutput`, secret helpers, and `ProcessorBuilder` to assert names, paths, dependencies, and tags without contacting AWS.

Always trace the full path contract before declaring a port viable: repository task filename, `ProcessingStep.code`, `ProcessingInput.destination`, container workdir, loader fallback path, and downstream output/input paths. If two config loaders exist, identify which one each runtime imports and test both only when both are intentionally supported. A fake dependency cannot help if the module imports a concrete cloud client or missing symbol before the injection point; either move the import behind the seam or patch the module tree before import.

See `references/sagemaker-pipeline-recon-seam.md` for a concrete checklist and failure patterns. See `references/sagemaker-pipeline-prefix-downloads.md` for the validated remote-definition/step-failure and broad-prefix download investigation. See `references/ad-hoc-contract-verification.md` for a reusable temporary-probe recipe.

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

### Python/uv runtime upgrades

For an existing application moving to uv and a new CPython minor, first establish which manifests feed the deployed image, prove compatibility with target-interpreter installation (not resolver success alone), and pin any user-protected renderer/version in both project metadata and a contract test. Verify every supported Dockerfile and exercise a real minimal artifact operation inside the built runtime image. Keep inactive legacy manifests and external integration-test limits explicit instead of presenting a partial migration as repository-wide. See `references/uv-python-runtime-migrations.md` for the full checklist.

## Reusable package scope and pre-existing work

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

## Durable tests for query migrations

For a query migration that was initially explored in a notebook, prefer a committed offline pytest module as the durable regression artifact when the notebook is removed or is only an exploratory harness. Test the generated SQL contract rather than embedding credentials or requiring Redshift for every test: assert external-table names, temporary-table materialization, platform aliases, timestamp normalization, whitelist propagation, and extraction-call aggregation. Use a small fake Athena/provider object and monkeypatch the database reader only at the boundary; keep one separately authorized live smoke execution for engine behavior.

Run the focused module with the repository's import path explicitly when the project is non-package mode (for example, `PYTHONPATH=. .venv/bin/pytest -q tests/path/test_query.py`). Then run the broader suite separately. If broad collection is blocked by an unrelated optional dependency, report the exact test/module and missing package rather than treating the focused regression suite as full-suite green. Keep source and test changes distinct in the status/diff report, and update the ticket note when the exploratory notebook is replaced by tests.

## Spectrum/Iceberg query migration checks

When validating a migration from regular Redshift tables to Spectrum/Iceberg external tables, do not assume that a syntactically valid multi-CTE query will plan the same way. Redshift may inline a CTE that reads an external table each time it is referenced; repeated expansion can produce an internal `Relation ... already exists` error even when the physical external table is unique.

1. Test each new external table with a direct, read-only `SELECT ... LIMIT` first. This separates catalog/schema access failures from query-plan failures.
2. For a sample of a multi-source extraction, read each external table once into a temporary table, preserving an explicit source/platform column, then run the reusable ranking and aggregation logic against the temporary relation.
3. Cap rows at the external-table boundary (per source) as well as at the final result. A final `LIMIT` alone may still scan and join a large external dataset.
4. If the old implementation ran one query per platform, preserve its semantics in the combined query by carrying platform through joins and window `PARTITION BY` keys; otherwise users can be ranked across platforms unintentionally.
5. Treat the temporary-table workaround as a test harness or deliberate staged extraction design. It is multiple SQL statements even though it replaces three platform reads with one downstream feature query; do not describe it as a single statement.
6. If materialization is disallowed, preserve the original one-query-per-platform shape and access each Spectrum table directly in the CTEs; do not wrap an external table in a derived subquery merely to add a platform literal. Spectrum can reject that nested expression with `Expression is not supported by Spectrum`.
7. Do not put `LIMIT` inside a subquery that refers to a nested/external Spectrum table; Redshift can raise `A subquery that refers to a nested table cannot contain LIMIT clause`. Keep bounded limits in a direct top-level probe or at the final result, and state that final limiting may not reduce the external scan.
8. Distinguish an hourly schedule from an hourly history window. For user-event features, select active users from the previous hour but retain the required history window (for example, seven days) for ranking and previous-event aggregation. Applying the one-hour predicate to both stages can make valid platforms disappear because `HAVING COUNT(previous_item) >= 2` is evaluated against too little history.
9. When validating platform coverage, add stage-level counts for the materialized source and `active_users` before interpreting a missing platform as a schema failure. Joins to ads/locations/users, category filters, and minimum-history predicates can remove a platform after the source load succeeds.
10. If source, active-user, and dimension-join counts all contain every platform but the final result does not, instrument `previous_events` and the final join separately. In a combined query, carry `platform` through the source union, active-user joins, ranking partitions, previous-event joins/grouping, and final `ROW_NUMBER`; a user-only key can silently collapse or cross-match platform histories. When replacing three reads with one, verify the generated SQL and the extraction call count independently; static SQL checks do not prove the live Redshift result.

See `references/spectrum-iceberg-query-migration.md` for the collision symptom, isolation sequence, materialization template, hourly-schedule/history-window distinction, platform-preserving combined-query pattern, and no-materialization fallback.

## Fixed categorical vocabularies and feature-index contracts

When a ticket provides a categorical mapping for a model or transformer, treat the mapping order as part of the serialized feature contract. Do not alphabetize or otherwise normalize the list: extract the first-seen mapped-value order from the authoritative ticket/JSON, assert the expected count, uniqueness, representative positions, and encoder width in tests, and document that reordering changes downstream feature indexes. Keep a dedicated canonical vocabulary separate from any legacy vocabulary so rollout can be environment-controlled.

Normalize missing, blank, and out-of-vocabulary values to an explicit `Unknown` bucket before encoding; retain encoder-level unknown handling only as a defensive fallback. Apply the same normalization contract to ad features and historical categorical features so user/ad dimensions remain aligned. This normalization must run in inference as well as retraining: replacing JSON artifacts alone maps a legacy slug to an all-zero vector when the runtime encoder receives the slug directly. Put the shared normalization at the transformer boundary, copy input DataFrames before editing, and test that canonical and legacy representations produce equivalent features. Before editing, inspect `git status --short --branch`, preserve pre-existing untracked work, and create/switch to the ticket branch from the actual implementation checkout—not a similarly named repository or sparse donor. Verify the resolved vocabulary at runtime with a side-effect-free import or focused test, then document the source ordering, unknown behavior, validation commands, and any deliberately skipped staging/production execution in the relevant project ticket. For the complete contract, also assert that each retrained ONNX model input width equals the corresponding transformed feature width and that artifact handoff is atomic across models and transformers.

## Manual STG training notebooks

When creating a notebook for manually checking a SageMaker training path, keep it an explicit, local/manual harness rather than a hidden deployment trigger. Load `ENV=stg` before importing the project configuration, resolve paths from a configurable local artifact directory, require a manifest plus transformer/embedding artifacts, and fail clearly when inputs are absent instead of falling back to production or downloading implicitly. Default training to disabled (`RUN_TRAINING = False`) and use a bounded smoke configuration (one or a few batches, one epoch, zero workers); make enabling training an obvious cell-level decision. Reuse the production trainer and transformer constructors so the notebook validates the real feature dimensions, but do not duplicate pipeline upsert/start/export logic. Include a local inference-contract cell that feeds equivalent canonical and legacy category fixtures through both user and ad normalization boundaries and asserts equal normalized values/features, including historical comma-separated categories and `Unknown`. For STG manifests with one chunk, explicitly reuse the training chunk for validation only as a smoke-test accommodation and label it as unsuitable for quality measurement. Validate notebook JSON and compile every code cell after stripping Jupyter magics; ensure newly inserted cell sources contain actual line breaks rather than escaped newline text, and report static validation separately from actual data/training execution. See `references/manual-stg-training-notebook.md` for the cell contract and safety checklist.

## Manual LLM evaluation notebooks

When adding a notebook to exercise an existing LLM adapter, inspect the adapter's constructor, environment requirements, request/response contract, and prompt resolver first. Inject the real adapter into the production processor so the notebook tests the current batching, JSON parsing, retry, and alignment path rather than creating a second inference implementation. Keep model configurations explicit and support a user-editable list for comparisons, but default to one known model ID instead of assuming regional/provider availability. Set provider environment variables before runtime imports when required, keep real inference disabled by default, use a small deterministic fixture, and restrict optional exports to an explicit local path. Add an offline payload assertion before the live cell, validate notebook JSON and every code cell with AST parsing after removing magics, and distinguish static/offline verification from live provider execution. Do not claim quality or deployment readiness from an integration smoke test; labeled evaluation and separate metrics are required. See `references/manual-llm-evaluation-notebook.md` for the reusable checklist.

## Simulating STG retraining from produced inputs

When a user wants to manually simulate an STG retraining pipeline in a notebook, reproduce the retraining-consumer path from the exact artifacts emitted by upstream STG jobs rather than silently rebuilding or approximating upstream extraction. Make the stages explicit and ordered: read-only materialize the STG manifest/base artifacts, validate manifest chunk and embedding references, run the production transformer-refit implementation, load the refitted artifacts, construct the production dataset/model/trainer, and optionally run bounded local training/inference. Keep every external operation opt-in with obvious flags; default downloads, refitting, training, publishing, deployment, and SageMaker execution to disabled unless explicitly enabled.

Before fitting an ID-indexed embedding transformer, measure coverage of the sample and training data against `keys.npy`; fitting on arbitrary first rows can fail when historical parquet rows reference IDs absent from the embedding artifact. Filtering the fit sample is sufficient for a dimension smoke test only when full training coverage is checked separately, because streaming dataset transformation can fail later. Do not claim a complete pipeline simulation when the notebook only consumes upstream outputs: distinguish upstream Redshift/Feature Store extraction from local reproduction of retraining, refitting, training, and inference. Validate notebook code by parsing code cells after removing IPython magics, and report static validation separately from any live STG execution.

For category refits, avoid eager evaluation of a fallback dictionary lookup such as `mapping.get(value, mapping["unknown"])`; Python evaluates the default before `.get()`. Resolve the value first and then apply the explicit `Unknown` fallback. If a fitted statistic legitimately has no observations (for example, all rows lack previous-price history), use an intentional baseline only when it matches the transformer's existing missing-value semantics, and emit a warning rather than allowing an opaque estimator error.

## Resuming failed SageMaker retraining executions

When a SageMaker Pipeline retraining execution fails after expensive upstream steps, do not imply that the failed execution can resume in place. First inspect the execution and step statuses, then inspect the published pipeline definition and the repository's checkpoint contract. A safe retry is a new `start` execution with the same stable `run_key` and `resume_from_archive=true`, but only after verifying that each checkpoint is `SUCCEEDED` and every referenced S3 output still exists. The new execution reruns the failed step and downstream steps while upstream tasks restore their checkpoints; it does not skip the failed step.

Use read-only AWS checks before any start: `describe-pipeline-execution`, `list-pipeline-execution-steps`, checkpoint `head-object`/manifest reads, and exact input-artifact `head-object` checks. Preserve the original run key exactly as stored in the checkpoint JSON; do not substitute `auto` when retrying a known failed run. Distinguish `start` (use the already-published definition) from `upsert-and-start` (publishes a new definition and starts it). If the failure is an input path/404 contract failure, repair or provision the input first and verify it exists; restarting with the unchanged published definition only repeats the failure. Keep production upsert/start behind explicit authorization, and report checkpoint reuse separately from actual cloud execution success. See `references/sagemaker-retraining-resume.md` for the command sequence and verification matrix.

## Cloud object-store URI boundary debugging

When a cloud-backed job reports an illegal S3 key, first determine whether the malformed URI is produced by repository code or by provider metadata/client joining. Search the repository for the exact key/error and all URI construction sites, then perform read-only metadata inspection of the named resource. For SageMaker Feature Store, compare `OfflineStoreConfig.S3StorageConfig.S3Uri` with `ResolvedOutputS3Uri`: a valid resolved URI with one separator but a failing key containing `//` indicates a consumer join bug, typically `f"{base}/{suffix}"` without trimming separators, rather than a pipeline graph or model-training defect.

For a failure reported by a downstream SageMaker Processing step, trace its `ProcessingInput.source` backward to the upstream `ProcessingOutput.destination` and the selected environment's effective config. A bucket-root or broad shared prefix can recursively expose unrelated objects—including a malformed Feature Store key—even when the failed step did not create or logically need that object. In that case, isolate the producer output under a dedicated application/environment prefix and test that the broad root is absent; do not start by rewriting the unrelated object or changing the SDK. Load `references/sagemaker-pipeline-prefix-downloads.md` for the step-definition inspection and regression-test workflow.

Use a minimal normalization contract at the owning downloader boundary: `f"{base.rstrip('/')}/{suffix.lstrip('/')}"`. Do not silently rewrite provider metadata or mutate/recreate a Feature Group as a first response. If the joiner is an external dependency, report the exact dependency/runtime version separately, offer a configuration workaround only with explicit authorization, and distinguish read-only metadata evidence from an AWS state change. Verify the local environment against the repository lockfile; an import/version check from an unrelated or stale virtualenv is not evidence about the deployed SageMaker image. See `references/cloud-object-store-uri-debugging.md` for the investigation and evidence template.

## Dependency-symbol and lightweight-test verification

When a bug report names an exception or symbol from a third-party dependency, verify the exact symbol in the locked runtime before writing an import or compatibility layer. Check the repository manifest/lockfile and the installed package source or a side-effect-free import probe; a plausible symbol name may not exist in the pinned version. If the dependency is absent from the current environment, do not install a heavyweight optional extra merely to run a focused regression test.

For a cloud-facing function with expensive imports, extract the provider-boundary behavior into a small pandas/stdlib-only helper and test it with injected fakes. The focused test should cover the expected empty-result exception, a successfully returned empty DataFrame, and propagation of unrelated exceptions. Use the repository's test runner when available; otherwise use `python -m unittest` or an ad-hoc verifier and label the result accurately. Keep the production catch narrow: matching an exact exception class name can be a compatibility fallback only when the locked dependency exposes no importable public class, and all other exceptions must be re-raised.

## Cloud-backed contract migrations and verified dry runs

When changing an externally consumed payload contract in a cloud-backed pipeline, preserve the current contract as an explicit compatibility path and add the new contract behind an opt-in version selector. Keep snapshot comparison, retry, resume, and fail-safe checkpoint behavior version-specific; never replay a legacy pending payload through the new publisher. Validate the new contract at the transport boundary, publish the smallest externally meaningful unit per request when required by the RFC, and inspect the installed client signature before inventing ordering-key or partition arguments.

For local test data sourced from S3, list and date-sort the remote objects first, download exactly the newest required fixtures, inspect headers and row counts without printing sensitive rows, and test deterministic transformation from real fixtures. If a repository ignores CSV files, force-add only the explicitly approved fixture paths after reviewing size and data policy. Add a copy-pasteable dry-run command using local fixtures, explicit contract version, and `--dry_run`; execute it and require a log proving that no publish or checkpoint write occurred. Do not call a cloud-backed integration test successful when only the dry run was exercised.

Use the repository's own interpreter for verification. If a uv environment is present but lacks test/lint entry points, install the missing tools into that environment with `uv pip install --python .venv/bin/python pytest ruff` (or the project-declared equivalent) before running tests. Avoid an isolated `uvx` runner for project tests when it cannot see project dependencies such as pandas; report unavailable type checking separately rather than fabricating a pass.

See `references/cloud-backed-contract-migrations.md` for the reusable fixture, versioned-checkpoint, transport-test, and dry-run checklist.

## Pitfalls

- A README can describe an older layout; prefer executable entry points and CI wiring when they disagree.
- A library with similar surface APIs may still differ in text rasterization, alpha blending, frame rounding, audio muxing, or resource usage; compare representative output before selecting it.
- A clean import or AST parse does not prove runtime correctness; cloud-backed modules may perform side effects during import.
- A stage-level diagnostic that reaches all platforms does not clear the aggregation/final-ranking stages; check minimum-history predicates and platform-aware keys there.
- Environment names in CI do not guarantee that every job is environment-safe; inspect job scripts and hardcoded production/staging values.
- A full test run may fail during collection because of an undeclared optional dependency. Run the valid subset only after recording the exclusion and reason.
- Do not turn a one-off missing binary or credential into a permanent tool limitation; capture the working setup workaround instead.

## Supporting reference

See `references/uv-project-verification.md` for the reusable uv setup, metrics, and verification recipe discovered during repository reconnaissance.
