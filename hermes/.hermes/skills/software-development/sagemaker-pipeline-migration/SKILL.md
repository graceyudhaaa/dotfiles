---
name: sagemaker-pipeline-migration
description: "Use when migrating apps into SageMaker pipelines."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [sagemaker, pipelines, processing, mlops, migration, testing, aws]
    related_skills: [project-reconnaissance, training-pipeline-porting, test-driven-development, requesting-code-review]
---

# SageMaker Pipeline Migration

Migrate an existing ML application into a SageMaker Processing/Pipeline project while preserving application behavior, making cloud boundaries testable offline, and keeping deployment actions explicit. This is a class-level workflow for review classification, batch inference, feature processing, and similar Python ML services; adapt the data source and model client without copying the task-specific implementation blindly.

## Trigger

Use when a repository contains an application or historical branch that must become a SageMaker Processing pipeline, especially when the target is sparse, the donor branch has import-time AWS side effects, or the intended workflow includes extraction, model inference, container publishing, and pipeline upsert/start actions.

## Non-negotiable boundaries

- Treat a donor branch as source material, not as a complete implementation to merge wholesale.
- Separate offline pipeline definition from AWS-mutating actions. Importing or building a pipeline must not upsert, start, schedule, read secrets, query data, or call a model.
- Do not run a real AWS/staging smoke execution until environment readiness and explicit authorization are established.
- Never preserve credentials, tokens, passwords, private endpoints, or connection strings; redact them in notes and reports.
- A delegated agent's claim is not verification. Re-read the resulting files, inspect the commit and status, and rerun the relevant checks in the parent context.

## Workflow

### 1. Reconnaissance and scope

1. Confirm target path, branch, status, recent commits, and tracked tree.
2. Inspect candidate donor refs with `git ls-tree -r --name-only`, `git show <ref>:<path>`, and `git diff --stat`; distinguish donor-only files from files actually present in the target.
3. Read the donor manifest, lockfile metadata, entrypoints, application package, configuration, processing scripts, Dockerfile, CI, and tests before editing.
4. Compare existing SageMaker conventions in related repositories: `PipelineSession`, `ProcessorBuilder`, `ProcessingStep`, tags, network configuration, and explicit action entrypoints.
5. Write an approved implementation plan with a clear baseline-import boundary and a deferred AWS execution stage.

### 2. Baseline import

When the target is sparse, port only the approved baseline paths using an explicit allowlist. Preserve donor files byte-for-byte unless the task explicitly authorizes a change; package initializers and README guidance can be added when required. Do not silently import later pipeline behavior, generated files, notebooks, or unrelated configuration.

After import:

- run `python3 -m compileall -q` on the imported packages;
- run package initializer/import checks that do not contact AWS;
- inspect `git diff --check` and `git show --stat`;
- keep `.hermes/` plans and generated caches out of the implementation commit.

### 3. Normalize configuration and path contracts

Create one deterministic loader seam with an explicit optional path, environment selection, and reset/reload behavior. Test, in order:

- a temporary TOML file and nested key access;
- `ENV` switching and defaults;
- the SageMaker ProcessingInput path;
- repository-local fallback resolved from the repository root, not from a package subdirectory;
- module-global cache reset/reload;
- import without secrets or a cloud client.

Trace the complete path contract before writing the pipeline: repository task filename, `ProcessingStep.code`, `ProcessingInput.destination`, container workdir, loader path, and downstream output/input locations. A directory destination such as `/opt/ml/processing/input/config` must agree with the loader's expected file path. Catch singular/plural task filename mismatches early.

SageMaker ProcessingInput destinations are directories even when the source is a single file. Never use a file-looking destination such as `/opt/ml/processing/input/config/settings.toml`; it can create a directory at that path and make Dynaconf report `[Errno 21] Is a directory`, followed by misleading missing-key errors. Mount the directory and resolve the basename inside it (`/opt/ml/processing/input/config/settings.toml`). If preserving compatibility with an already-created old job, check `is_file()` first and, when the expected path is a directory, resolve the nested basename (`.../settings.toml/settings.toml`) before passing a path to Dynaconf. Add a regression test for both the new directory destination and the legacy nested layout. Use the actual installed integration utility module path (for example, `scarlet_mlops.utils.redshift`) and verify imports without opening a live database connection. Keep local/ad-hoc evidence distinct from AWS execution; regenerate or upsert the pipeline before claiming the deployed mount is corrected.

### 4. Refactor processing tasks into offline-callable units

Each processing task should have a small callable such as `run_extraction(...)` or `run_classification(...)` and a thin `main()` for the container. Keep database, object-store, model-client, date, and filesystem dependencies behind injection points or runtime-only imports.

#### Keep reusable utilities out of the task-script directory

Treat `pipelines/tasks` as the runtime entry-point boundary, not as the general-purpose application package. It should contain only scripts invoked by SageMaker `ProcessingStep.code` plus the minimal package initializer. Place reusable path, date, parsing, validation, and discovery helpers under the importable application package (for example, `playstore_review/input_discovery.py`) and import them from the task scripts. When relocating a helper, move the implementation rather than leaving a compatibility copy in `pipelines/tasks`, update every consumer, and verify there are no remaining imports or files for the old task-local utility. Existing task tests should exercise the new package import so the runtime container path remains covered.

This boundary keeps task directories easy to map to pipeline steps, prevents utility modules from being mistaken for executable processing jobs, and makes shared behavior available to non-pipeline callers without coupling them to SageMaker entry points. Existing task tests should exercise the new package import so the runtime container path remains covered.

For retraining pipelines, apply this boundary strictly: `pipelines/<feature>/` should contain the pipeline-definition module and `tasks/` should contain only thin SageMaker entrypoints. Put data-window contracts, SQL builders, manifest schemas, recent/archive path logic, and transformer implementations under the image-included application package (for example, `gandalf/`). A task may own orchestration and CLI parsing, but it must not be the canonical home of a reusable SQL query or artifact definition. Document every new or modified function and class with a clear docstring; treat missing docstrings as a code-quality finding and include them in focused lint/review checks.

#### Environment-specific windows and dual output contracts

When a plan specifies different staging and production data volumes, encode both the duration and expected chunk count in environment-scoped settings and validate them at task startup. For example, a one-day staging window with one daily chunk must not silently fall back to a production-sized default. Use an explicit chunk size and reject non-divisible windows or inconsistent expected counts.

If a Processing task produces both a recency handoff and an archival copy, write both local trees in the task. Choose the upload contract deliberately: use separate `ProcessingOutput`s when SageMaker should own synchronization; if the task must upload through an integration utility such as Scarlet MLOps `S3Utils`, a manual-upload requirement does not mean `ProcessingOutput` must be empty. Retain a separate marker `ProcessingOutput` when it is useful for graph/output visibility, but point it at a completion-marker directory rather than the directory containing manually uploaded data, otherwise SageMaker uploads the data a second time. In the manual-upload case, downstream `ProcessingInput`/`TrainingInput` sources are stable S3 prefixes, so add explicit `depends_on=[producer_step]` relationships; static S3 URIs do not create SageMaker graph edges. For `S3Utils.upload_file(local_file_path, bucket, s3_key, ...)`, parse `s3://bucket/prefix` into `bucket` and a key without the `s3://` scheme; passing the full URI as `s3_key` creates an incorrect object key. Log retrieval start/completion, upload destination, success, and failures with exception context, without per-row or noisy diagnostics. Keep downstream inputs pointed at the recent prefix; archival output is for retention and audit, not implicit downstream discovery. Compute archival date partitions at runtime using the configured business timezone, not while building the pipeline definition. For retraining archival retention, use a month-level partition `YYYY/MM` (for example `2026/08`) rather than a day-level `YYYY/MM/DD` path; apply the same convention consistently to local directories, S3 prefixes, artifact-layout helpers, manifests, and tests. Include the recent and archival URIs in their respective manifests and test both output trees with a fixed clock. For large chunked retrievals, upload each chunk immediately after writing it and delete the local file only after a successful upload. Release the per-chunk DataFrame/reference at the end of each loop iteration. Do not accumulate all chunk DataFrames in memory or retain every local parquet copy until the run completes. Distinguish bounded per-chunk memory from intentionally cumulative state such as a deduplicated `all_ads_text` index; if that index can exceed memory, replace it with an incremental/staged deduplication strategy rather than relying on `del` alone. Upload and clean up summary artifacts (for example, combined ad text and manifests) after they are finalized.

#### Manifest-driven selective transformer refitting

For retraining transformer refit steps, do not mount the complete user-data output when the existing transformer JSON already declares its required source columns. Mount only the recent artifact manifest, read its `chunks` URI list, and download chunks one at a time into temporary storage. Load the existing exported `user_transformer.json` and `ad_transformer.json`, derive the ordered union of their configured `columns`, and project each Parquet read to only the required source column. Materialize each projected column to a named `.npy` file, then load those arrays for fitting individual transformer components. Do not fit and re-export a replacement `ColumnTransformer`: for every component, fit only that component and update its changed fitted attributes in the original configuration with `update_fitted_attrs_in_json`, preserving all unrelated JSON structure. For `OneHotEncoder`, use a dedicated category-update interface that writes `categories_` and the fitted metadata needed by `transform()` (`_infrequent_enabled`, `drop_idx_`, `_drop_idx_after_grouping`, and `_n_features_outs`); derive the L2 category values from the projected category column (for example `parameters_category_level2_name`) and preserve encoder constructor parameters such as `handle_unknown`. The task CLI should receive explicit paths for the manifest directory, output directory, and both base transformer JSON files; pipeline `job_arguments` must pass every required CLI argument, and ProcessingInput destinations must be directory mounts consistent with those paths. Test that chunk URIs come from the manifest, unused Parquet columns are not loaded, required columns are saved as `.npy`, fitted updates go through `update_fitted_attrs_in_json`, and L2 OneHotEncoder categories update without changing unrelated configuration. The base transformer JSON inputs are separate from the manifest-driven chunk input; do not assume `manifest.keys`/`embeddings` fields are source transformer locations when they are output fields filled by later steps.

For database-backed tasks, move the SQL builder into the image package and inject the database reader into the callable task function. Import the concrete database client lazily in the CLI `main()` so importing or unit-testing the task has no network or credential side effects. See `references/runtime-archival-output-keys.md`, `references/task-module-boundaries.md`, and `references/retraining-multi-output-contract.md` for related checks.

#### Keep the retraining pipeline directory executable-only

For repositories whose container image includes the application package, enforce this layout: `pipelines/<feature>/` contains the pipeline-definition module and `tasks/` contains only thin scripts passed as `ProcessingStep.code`; reusable artifact contracts, transformer/training implementations, validators, and shared helpers belong under the image package (for example `gandalf/`). A task wrapper may parse CLI arguments and call the package implementation, but must not duplicate the implementation. Move the implementation first, update tests and imports to the package path, then inventory the pipeline directory with a source-file glob and assert no reusable module remains there. Confirm the Dockerfile copies the package into the runtime image and that the task's container `PYTHONPATH`/working directory can import it. Keep `__init__.py` only when needed to preserve the package import boundary.

This is a source-layout contract, not just a naming preference: SageMaker copies task scripts separately through `ProcessingStep.code`, while the image supplies shared code. Do not move a task entrypoint into the image merely because it contains logic; extract its reusable callable into the package and leave the step-executed CLI shim in `tasks/`.

For every new or modified function and class, write a complete docstring. Function and method docstrings must explain each parameter and the return value when one exists; class docstrings must explain the class purpose and its externally relevant attributes or lifecycle. Keep task-entrypoint docstrings focused on runtime behavior and dependency boundaries. Use `references/docstring-contracts.md` for the retraining-specific contract and audit checklist.

For extraction:

- inject the database reader and output directory/clock where practical;
- execute each source query once;
- add stable source labels;
- preserve the documented output columns and write a deterministic CSV;
- define empty-input and external-read failure behavior explicitly.

For classification:

- inject a fake LLM/client in tests;
- discover or accept the mounted input file explicitly; recursive discovery should prefer the canonical extraction filename and reject ambiguous candidates rather than choosing nondeterministically;
- make text-column mapping explicit when extraction and inference use different names;
- persist structured results and raw model responses if the pipeline needs both;
- define a stable empty-input output schema and skip model calls when the input has zero rows;
- fail clearly on malformed model output or batch failures instead of silently truncating results, including the failed batch number and original exception in the propagated error;
- keep the concrete Nova/Bedrock import lazy when a fake client is injected, so legacy settings/tool imports cannot break offline task collection.

Do not import a concrete Nova/Bedrock implementation before the injection seam is available. If a legacy model module imports a missing settings symbol or accesses environment variables at import time, move that dependency behind runtime construction or provide a narrow compatibility accessor covered by tests.

### 4a. Run-scoped continuation and memory-bounded refit

When a scheduled retraining execution can fail after expensive extraction or embedding, keep the complete published graph intact and make the upstream Processing steps idempotent inside the task. Do not permanently switch the graph to a reduced `use_existing_artifacts` variant: pipeline-construction branching changes future scheduled executions and is not a safe retry mechanism.

Use this contract:

1. Pass an explicit stable run-window key as a pipeline parameter (for example, a timezone-aware planned-start/planned-end pair encoded as `start__end`). Treat the default `auto` value as a request to derive the key from the current planned data window; never use the mutable `recent/` prefix or the latest execution alone as identity.
2. After a step completes all output validation, upload immutable run-scoped artifacts below `retraining/runs/<run_key>/...`, then write a `SUCCEEDED` checkpoint under `retraining/runs/<run_key>/checkpoints/<step>.json`. Publish the checkpoint last and read it back. A checkpoint must include the run key, step name, status, and every referenced output URI.
3. At the beginning of `GetUsersDataStep` and `GenerateAdsEmbeddingStep`, look up the checkpoint for the same run key. Validate the checkpoint metadata and download/probe every referenced artifact before restoring it into the current Processing output layout. Missing or invalid checkpoints must fall through to normal execution; they must never cause a partial or cross-window restore.
4. Keep `resume_from_archive` separate: it resumes an interrupted extraction within a run, while the durable checkpoint skips a fully successful upstream step on a retry after a downstream failure.
5. Always rerun downstream refitting after an upstream restore. A new run-window key must have no matching checkpoint and must execute extraction and embedding normally.
6. Test missing, valid, invalid, and cross-run checkpoints; atomic publication; same-window retry after refit failure; new-window execution; and preservation of the normal ordered graph. Use fake object-store clients for offline tests and never claim an STG/AWS execution from local definition tests.

For OOM-prone `RefitTransformersStep`, process one declared transformer component at a time. Read only the component's required columns from one manifest-listed parquet chunk, use disk-backed `numpy.memmap` or another bounded accumulator for estimator input, delete chunk/component state in `finally`, and force collection where the estimator retains large temporary arrays. Update only the selected component's fitted attributes and constructor/configuration parameters in the existing transformer JSON. Reload the exported JSON and transform a bounded validation frame before ProcessingOutput/S3 publication. Do not publish artifacts or a success checkpoint before this reload/transform validation passes. Use a component-start/component-release probe or equivalent test to demonstrate that multiple components are not simultaneously retained.

See `references/retraining-run-checkpoints-and-memory-bounded-refit.md` for the schema, restore contract, test matrix, and failure-mode checklist.

### 5. Build the pipeline without side effects

Implement a pure `build_pipeline(...)` that receives settings, role/secret-derived values, session, paths, and optionally a processor factory. It should construct tagged processors and steps with:

- extraction and classification steps;
- explicit input/output names and destinations;
- correct `depends_on` relationships;
- consistent `PipelineSession`, instance type, image URI, role, network, and environment values;
- tags from the repository's established `ProcessorBuilder` convention.

The module-level default should only expose definitions or factories. Put `pipeline.upsert(...)` and `pipeline.start()` behind explicit CLI actions such as `definition`, `upsert`, and `start`. Tests must assert that import/build does not call either mutating method.

#### Make the pipeline module the operational script

Keep the pure `build_pipeline(...)` function in the same module when practical, but make that module—not an unrelated service `main.py`—the owner of pipeline deployment actions:

1. Add an executable `main(argv=None, pipeline_builder=None)` and an `if __name__ == "__main__"` guard in `pipelines/pipeline.py`.
2. Dispatch `definition`, `upsert`, and `start` there; keep the builder injectable so offline tests can use a fake pipeline object.
3. If direct invocation is intentionally a deployment command, make its default action explicit and documented (for example, no argument means `upsert`), while keeping module import side-effect-free.
5. Leave application/server entrypoints separate. If backward compatibility requires old wrappers, make them lazy delegates to `pipelines.pipeline`, not a second implementation of the action logic.
6. Treat the CI command as part of the operational contract: invoke the module with an explicit action (for example, `python -m pipelines.<feature>.<module> start`) rather than relying on its default. Verify that the target module actually parses and dispatches that argument; Python will otherwise accept `sys.argv` silently and the module may continue running its default upsert path. Add an offline CI text/contract assertion for the command and a unit test for the dispatch. Keep scheduler jobs on the start-only action; definition publication and schedule registration belong to a separate explicit upsert/deployment action unless the requirement explicitly calls for both in one job.
7. Test the externally visible behavior: default action, each explicit alternate action, and zero calls during import. Do not run the default deployment command in offline verification; use injected fakes or `--help` for script smoke checks.

This avoids a misleading “utility” pipeline module and prevents action semantics from drifting between the service CLI and the actual SageMaker pipeline script. See `references/operational-pipeline-entrypoint.md` for the reusable contract and fake-dispatch recipe.

#### Validate Processing instance types against the account and history

Do not infer that an instance type is available merely because it is valid in the SageMaker API. Account-level Processing quotas can be zero for a valid family, producing `SAGEMAKER_RESOURCE_LIMIT` at `CreateProcessingJob` time. Before changing a Processing instance type, inspect the repository's prior working commits for the exact step-to-instance mapping with `git log -S`, `git show <commit>:<path>`, and targeted diffs. Preserve the last known-good type as the default when current configuration has drifted, while retaining an explicit environment override such as `pipeline.get_data_instance_type`.

For each Processing step, distinguish the instance contracts: data retrieval, embedding, transformer refit, model training, and export may historically use different types. Verify the complete pipeline step list after changing these settings; do not leave later steps commented out or merely constructed but omitted from `Pipeline(steps=[...])`. Offline tests should assert both the historical/default instance mapping and the ordered list of all expected steps. Report quota failures as deployment-readiness blockers and do not claim that a local definition change has taken effect until the updated definition is explicitly upserted.

#### Forward the IAM role during upsert

#### Pipeline parameter registration and definition validation

Any `ParameterString`, `ParameterInteger`, or other SageMaker pipeline parameter referenced by a step must also be included in the top-level `Pipeline(parameters=[...])` collection. Creating a parameter inline inside `ProcessingInput`, `TrainingInput`, a condition, or another step is insufficient: SageMaker can serialize the step reference while rejecting `Pipeline.upsert()` with `ValidationException: Unknown property reference [Parameters.<Name>]`.

Use one named parameter object, reuse that object in the step, and register the same object on the pipeline:

```python
model_artifact_uri = ParameterString(name="ModelArtifactS3Uri", default_value=default_uri)

ProcessingInput(source=model_artifact_uri, destination=input_dir)
Pipeline(name=pipeline_name, parameters=[model_artifact_uri], steps=[...])
```

When the exporter is being validated with the training step temporarily disabled, keep the known artifact URI as a `ParameterString` default but route the `ProcessingInput.source` through a named source variable. Leave the future switch to `retrain_model_step.properties.ModelArtifacts.S3ModelArtifacts` next to that assignment, and re-enable the training step in the pipeline graph when making the switch; this avoids hardcoding one execution URI into production once training resumes.

Verify this at two levels: add an offline regression assertion that the parameter is declared, reused, and registered; then build the real SageMaker SDK definition with secret/config helpers faked and local code/config paths replaced by `s3://` placeholders so definition serialization cannot trigger uploads. Parse the JSON and assert the parameter name appears in the top-level `Parameters` list. Do not treat a failed probe caused by missing local AWS configuration or an attempted SDK upload as evidence about the pipeline contract; remove those side effects before retrying. See `references/pipeline-parameter-registration.md` for the reusable probe pattern.

The role used to construct a processor is not automatically supplied to the SageMaker `Pipeline.upsert()` call. Treat the resolved role as pipeline deployment metadata and explicitly pass it at the mutating boundary:

```python
pipeline.upsert(role_arn=resolved_role_arn, tags=pipeline_tags)
```

Keep this separate from pure definition construction: retain the resolved role on the returned definition or in an explicit deployment context, then forward it only for `upsert`. Confirm the installed SDK signature before relying on implicit defaults; SageMaker SDK v2 exposes `role_arn` on `Pipeline.upsert()` and raises `ValueError` when it is absent. Add an offline fake-pipeline test that captures `upsert()` kwargs and asserts the role and tags, while also asserting that `definition`, import, and `start` paths do not upsert. A role passed only to `ProcessorBuilder` is insufficient evidence that pipeline upsert is configured.

#### Runtime-generated archival output prefixes

When a Processing step exports artifacts under an execution-date-dependent archival prefix, compute that prefix inside the Processing task at runtime—not in pipeline construction. Pipeline definitions are normally published once and then executed repeatedly, so embedding a date in `ProcessingOutput.destination`, `Join`, or pipeline parameters creates stale or per-build definitions.

Use this contract:

1. Keep `ProcessingOutput.destination` as a stable root, such as `s3://bucket/models/`.
2. Choose a local output workspace that the Processing user can actually write. The standard `/opt/ml/processing/output` source is valid and should be preferred when the Processing image runs as root. If the image runs as non-root, SageMaker may create the ProcessingOutput source root-owned; either arrange a root startup step that grants access before dropping privileges or pre-create and use a dedicated writable Processing path. SageMaker rejects paths outside `/opt/ml/processing`, such as `/opt/ml/code/output`. Keep the stable S3 destination prefix (for example, `s3://bucket/models/`) so the resulting key remains `models/YYYY/MM/DD/...`.
3. In the task, derive the date path with an explicit clock seam; use the documented business timezone (for example, `Asia/Jakarta` for Indonesian data) when the archive convention is calendar-based and executions may cross local midnight. Explicitly call `archival_dir.mkdir(parents=True, exist_ok=True)` before invoking the exporter, even if a lower-level exporter also creates its target directory.
4. Write the export beneath `root/YYYY/MM/DD/`, preserving any artifact-specific subdirectories or filenames. The resulting S3 key is the stable root plus the task-created relative path, for example `models/2026/08/14/users/user_tower.onnx`.
5. Test the helper with a fixed date and assert that the pipeline source contains no date formatting or execution-date interpolation.
6. Do not read the date at module import time; resolve it when `main()` executes inside the Processing container.

Keep publication and execution separate as well. Provide one explicit deployment action that builds/upserts the definition and a separate start-only action that references the already-published pipeline. A scheduler must call the start-only path; it must not rebuild or upsert the definition on every run. See `references/runtime-archival-output-keys.md` for the file/path mapping and offline AST/fake verification recipe.

#### Date-partitioned ProcessingInput discovery

When a Processing task writes an artifact beneath a stable output prefix using a runtime `YYYY/MM/DD` directory, downstream `ProcessingInput` mounts can contain every historical execution under that prefix. Recursive discovery must not require exactly one filename match: that produces a misleading missing-file error once a second execution exists. Instead, filter to the canonical artifact filename, parse valid `YYYY/MM/DD` path components, and select the single candidate from the newest date partition. Preserve a clear ambiguity failure when candidates are mixed with undated paths or when multiple candidates share the newest partition. Apply the same selector to every downstream consumer (for example, classification and database insertion), not only the first failing step. Keep the pipeline S3 source/destination stable; date selection belongs in the runtime task. The focused regression should create at least two date partitions and assert the newest artifact is consumed, plus retain a mixed/ambiguous case.

See `references/date-partitioned-input-discovery.md` for the reusable helper contract and regression recipe.

#### Environment-specific pipeline schedules

When a pipeline must run on a recurring cadence in only one environment, keep schedule configuration separate from pure definition construction:

1. Build the pipeline definition without calling `put_triggers`, so `definition` remains offline-safe and side-effect-free.
2. In the explicit deployment path, call `pipeline.upsert(...)` first; SageMaker requires the pipeline to exist before `put_triggers(...)` can create an EventBridge schedule.
3. For the production environment only, attach one `PipelineSchedule` using the repository's explicit cadence (for example, `rate=(1, "day")`) and pass the resolved execution role to `put_triggers`.
4. For staging/non-production environments, skip `put_triggers` entirely. Do not infer scheduling from the CI job name or accidentally attach a schedule during `start`.
5. For cron-based schedules, record the timezone as part of the contract and verify the exact expression against the provider's cron semantics. Do not silently interpret a user-provided local time as UTC; if the provider uses UTC by default and no timezone was specified, call out that assumption before deployment.
6. Preserve environment and role as construction metadata on the pure definition so the deployment dispatcher can make this decision without reloading configuration or computing a different role.
7. Add offline fake-pipeline tests that assert PRD performs exactly one daily trigger after upsert and STG performs none; also assert the schedule name and role forwarding.

The SDK-specific constructor and verification details are in `references/pipeline-schedule-triggers.md`.

### 5a. Idempotent Redshift loads for rerunnable review pipelines

When a processing pipeline can be retried or run multiple times in one day, do not append rows with fresh surrogate UUIDs and use the load timestamp as identity. Preserve a stable upstream natural key through every processing step (for review data, typically `(source, review_id)`), while retaining the UUID as a surrogate identifier: generate it for a new key, preserve the target UUID on matched keys, and update mutable classification fields in place. Validate non-null keys, deduplicate the incoming batch deterministically (prefer the latest source timestamp when available), and keep platform/source in the key when IDs can overlap across stores.

Use a transaction-scoped staging relation and a parameterized/identifier-safe Redshift `MERGE` or equivalent transaction-safe delete/insert operation. Match only on the natural key, never on the generated UUID or destination insertion timestamp. Keep the database boundary injectable for offline tests, and test two-run convergence, changed-row update semantics, same review ID across separate sources, duplicate keys within one batch, and missing-key rejection. Confirm the destination schema has the natural-key columns and plan a one-time historical duplicate cleanup before the first merge; local tests do not prove concurrent-run behavior or schema readiness. For a legacy target without those columns, use the environment-aware dry-run-first migration and exact-match backfill procedure in `references/legacy-redshift-identity-backfill.md` before enabling the new loader. See `references/idempotent-redshift-loads.md` for the implementation contract and test matrix.

### 6. Container and CI alignment


Use one supported Python version across `pyproject.toml`, lockfile, Docker base image, and CI variables. Use one dependency installation strategy (for example, uv with the lockfile) and ensure the runtime package includes every import needed by processing tasks and the model client. Do not mix Poetry build metadata and uv installation accidentally.

For Processing entrypoints, audit imports against actual usage before adding dependencies. If a missing package is imported but its symbol is unused, remove the import rather than expanding the image dependency set; only add and lock a dependency when the runtime code genuinely uses it. After changing a producer's `ProcessingOutput` layout, trace every downstream task's manifest URI, `ProcessingInput` source, and local destination together. Update all three sides of the contract and verify the task source no longer references the retired path. A passing import/compile check is not enough if the task will next fail while locating the newly relocated artifact.

Validate that the image copies the application/config files required at runtime and that `ProcessingStep(code=...)` supplies task scripts when they are intentionally outside the image. CI should derive image tags consistently from the environment and update the matching config section without exposing registry credentials in logs.

### 7. Verification and review

Use vertical TDD slices: write a focused test, run it and confirm an expected RED failure, implement the smallest behavior, rerun GREEN, then refactor. Verify in layers:

1. syntax/compileall;
2. import checks without AWS;
3. focused config/task tests with fakes;
4. pipeline construction tests with mocked SageMaker/secret helpers;
5. container/package simulation if practical;
6. relevant full offline suite.

Run a two-stage review after each delegated task: specification compliance, then independent code quality/security review. Compare test failures against the pre-change baseline and classify unrelated failures honestly.

#### Specification-compliance review discipline

When reviewing an implementation against an approved plan, treat the plan's file list, task boundaries, and acceptance criteria as contractual—not merely explanatory. Review both the named commits and the current worktree, and explicitly distinguish committed files from untracked later-task work. For each task, trace the externally visible contract end to end (for example, extraction output columns -> classification default text column -> mounted pipeline input) rather than validating each unit test in isolation.

Record concrete findings with severity and exact file/line references. Passing focused tests is evidence only for the exercised cases; add adversarial checks for silent truncation, wrong result cardinality, mixed empty/non-empty inputs, missing explicit configuration paths, and default-path/schema mismatches. Verify that required test tools are declared in the project dependency groups/lockfile instead of relying on an already-populated virtual environment. Also inspect `git status --untracked-files=all`, generated caches/artifacts, and tracked files for secrets; do not clean or modify a review worktree unless explicitly authorized.

#### Fresh verification evidence

Treat a later request for "fresh," "ad-hoc," or "independent" verification as a new evidence requirement. Do not reuse earlier pytest output or a delegated agent's report as proof of the newly requested probe. Run the requested probe against the current checkout, capture its exact stdout and exit status, and label it separately from suite results. A temporary verifier should use an OS-managed temporary directory (for example, `tempfile.TemporaryDirectory(prefix="hermes-verify-")`) and exercise the externally visible contract with real fakes, not just repeat internal assertions. If cleanup is blocked by the environment, report the cleanup path and blocker explicitly; do not claim the artifact was removed or that a blocked cleanup invalidated a probe that already passed.

When agents share a worktree, parallelize only non-overlapping path ownership. Before accepting a delegated commit, independently inspect `git status --short --branch`, `git log`, commit stat, changed paths, and exact test output. Stage an explicit allowlist rather than `git add -A` because compile/test runs can leave `__pycache__`, `.pyc`, coverage files, and plans in the worktree.

## Retraining manifest and CLI handoff checks

For retraining pipelines, treat the ticket's manifest schema as the source of truth rather than extending manifests ad hoc. Keep the declared fields stable, initialize downstream-produced URI fields such as `keys` and `embeddings` to `null` in the data-extraction step, and have the embedding/refit steps update those fields in the corresponding recent and monthly archive manifests. Preserve the monthly `YYYY/MM` archive convention consistently across local paths, S3 URIs, and manifest references.

Trace every ProcessingStep entrypoint from its `argparse` definition to the pipeline's `job_arguments`, mounted `ProcessingInput.destination`, and `ProcessingOutput.source`. A task requiring `--input-dir` and `--output-dir` must receive both explicitly; matching the source directory alone does not satisfy the runtime contract. Add an offline pipeline-source regression test for required arguments and run the task's focused tests, compile check, Ruff, and `git diff --check`. After changing the definition, upsert it before attempting an STG execution; local tests do not update an already-published SageMaker pipeline.

The notebook is behavioral reference material, not a substitute for the executable task contract: extract its input file format, feature columns, output filenames, and serialization expectations, then implement or verify those in the importable `gandalf/` callable and keep the `pipelines/*/tasks/` file as a thin CLI entrypoint.

## Pitfalls

- Importing the donor pipeline may create a `PipelineSession`, read secrets, upsert, and start an execution immediately.
- A clean module import does not prove a SageMaker path contract is correct.
- A fake LLM is ineffective if a concrete cloud client or missing symbol is imported before injection.
- Extraction and classification can silently disagree on `content` versus `Review Text`; test the column contract end to end.
- Full-suite green claims are invalid when tests were skipped during collection; report the exact command and exclusions.
- Local compilation after staging can make the commit appear to contain unrelated generated files; clean and restage explicitly.

## Supporting references

- `references/upsert-role-contract.md` contains the SageMaker `Pipeline.upsert(role_arn=...)` failure signature, safe deployment-boundary fix, and offline fake-pipeline verification recipe.
- `references/migration-path-contracts.md` contains the reusable path/interface checklist and concrete donor hazards found during a representative sparse-repository migration.
- `references/offline-processing-migration-patterns.md` contains reusable extraction/classification handoff, lazy-client, pure-pipeline, container-secret, CI-contract, and fresh-probe patterns.
- `references/processing-config-mounts.md` contains the ProcessingInput directory-mount failure pattern, Dynaconf nested-file fallback, Scarlet utility import check, and offline verification recipe.
- `references/fresh-verification.md` contains the reusable recipe for fresh ad-hoc probes, exact evidence capture, and cleanup reporting.
- `references/spec-compliance-review.md` contains the reusable plan-compliance, handoff-contract, adversarial-check, dependency, and worktree-hygiene review checklist.

## Retraining package layout and local-flow verification

For retraining repositories, keep `pipelines/<feature>/` executable-only: pipeline definitions, `tasks/` entrypoints, and thin CLI wrappers. Put reusable code under the application package, grouped by domain (for example `gandalf/retraining/{artifacts,data,embedding,queries,transformers}.py`). Do not leave duplicate root modules or create a general-purpose `pipelines/retraining/utils/` directory. After moves, update production/test/notebook imports, search for stale old paths and filenames, compile/import renamed modules, and run focused tests, Ruff, and `git diff --check`. See `references/retraining-package-layout.md` for the detailed contract and local notebook flow.

## Completion checklist

- [ ] Donor and target trees inspected; scope boundary recorded.
- [ ] Baseline imported with an explicit file allowlist.
- [ ] Config loader has deterministic path/env/cache tests.
- [ ] Processing tasks are callable and safe to import.
- [ ] Classification has an offline fake-client seam and explicit column/error contracts.
- [ ] Pipeline construction is pure and tagged.
- [ ] Upsert/start are explicit actions, not import-time effects.
- [ ] Python/dependency/container/CI versions agree.
- [ ] Focused and offline full-suite checks pass or failures are classified.
- [ ] Delegated work was independently verified before reporting success.
- [ ] No AWS execution is claimed without real evidence and authorization.
