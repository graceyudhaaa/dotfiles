# uv and Python Runtime Migration for Existing Applications

Use this workflow when moving an existing Python application to uv and a newer CPython minor, especially when Docker is the deployed runtime and a media/native dependency must stay fixed.

## Scope the real runtime first

1. Record repository root, branch, dirty state, and HEAD. Use the ticket branch convention; if the ticket key/no-ticket policy is unknown, ask before creating a branch.
2. Inventory every manifest, Python pin, lockfile, Dockerfile, compose file, CI job, and entrypoint. Trace which manifest each deployed Dockerfile actually installs; a second `requirements.txt` can belong to a legacy API/notebook path and may not participate in the active image.
3. Preserve unrelated working-tree changes. State the migration boundary explicitly when other dependency environments are inactive or unclear; do not silently claim all repository environments were migrated.
4. If the user requires a library/version to remain unchanged, encode the exact distribution pin in the manifest and a focused contract test. Avoid import-only proof: also execute a small representative operation through that library.

## Check target-interpreter compatibility

Resolution and installation prove different things. First run uv resolution for the target Python, for example `uv pip compile --python-version 3.13 ...`; then create a disposable target-Python venv and install the candidate dependency set into it. Resolver success does not prove wheel availability, source-build viability, ABI compatibility, or runtime imports. Keep the disposable check outside the repository and inspect the exact build error before choosing replacement pins.

For a repo that is becoming a uv project, use a committed `pyproject.toml`, `uv.lock`, and `.python-version`. Prefer a narrow Python range such as `>=3.13,<3.14` when the deployment explicitly standardizes on that minor. Use `[tool.uv] package = false` for a dependency-managed application that is not an installable package; then use `uv sync --no-install-project` consistently in CI/Docker.

Update only dependencies shown to be incompatible with the target runtime or ABI. Native wheels (for example NumPy/OpenCV/Pillow combinations) need to be upgraded as a compatible set, then verified by importing the actual application modules. Remove or consolidate only dependencies proven unused by active code; avoid carrying obsolete extras that produce resolver warnings, but call out the scope of any removals.

## Keep Docker and CI on the same locked contract

For multi-stage images, copy `pyproject.toml` and `uv.lock` before application source to preserve dependency-layer caching. Install production dependencies in a uv-enabled builder with `uv sync --frozen --no-dev --no-install-project`, place the environment at a stable path such as `/opt/venv`, and copy it to a runtime stage using the same CPython minor and compatible base distribution. Install only the runtime system libraries required by the renderer/encoder in the final stage. Update every Dockerfile that is genuinely supported; do not assume a similarly named nested Dockerfile is unused without checking references.

Add an offline CI job that checks the lock, performs the frozen sync, and runs the repository's complete offline test selection. If new pytest modules are added while CI still invokes a narrow unittest command, update the CI command rather than assuming those tests are covered. Add a small contract test that asserts CI invokes the intended pytest selection and quality-check script, so later YAML edits cannot silently drop coverage. Use markers to keep live-service tests out of default CI and report the excluded scope/count. Keep rules compatible with existing MR and branch pipelines. Parse the final CI YAML with an available parser; YAML validity alone is not evidence that the intended tests or a registry push/deployment ran.

## Test-first contract and validation

For configuration migrations, add a small standard-library contract test before editing configuration and observe it fail. Useful assertions include:

- the Python requirement and `.python-version` agree;
- the frozen manifest retains the explicitly protected library/version;
- every active Dockerfile uses the target Python and frozen uv sync;
- CI exercises the locked environment.

Then implement the smallest migration and verify in layers:

1. `uv lock --check`, then sync with `uv sync --frozen --dev` using the target interpreter. For `package = false` repositories, add `--no-install-project` so uv installs the locked environment without trying to build the application as a package.
2. Focused contract tests and compile/import checks for the application entrypoint and native dependencies.
3. A representative local render/encode or other externally visible operation, asserting a real non-empty artifact and its basic shape/metadata.
4. Build each supported Dockerfile and run an import/artifact smoke check in the built runtime image; host success alone does not prove the image's system libraries or interpreter layout.
5. Run Ruff and ty separately from tests. Prefer project-declared, lockfile-pinned dev tools for CI. Scope checks to the active changed/runtime path when repository-wide checks have unrelated legacy failures or unavailable optional dependencies; make the checked paths explicit in a reusable script, do not hide the baseline by weakening rules, and report both scoped passes and repository-wide findings.
6. Parse CI YAML and run `git diff --check` (for tracked CRLF files, use a check configuration that treats CRLF as line endings rather than normalizing unrelated source lines).
7. Run broader tests separately. Identify tests that call live APIs or require credentials before invoking them; report excluded integration tests and unrelated existing failures precisely rather than claiming the suite is green.

Use `importlib.metadata.version("distribution-name")` to report an installed distribution version when a package does not expose `__version__`. Do not retry an assertion against an assumed package attribute without checking the distribution metadata/API.

## Staging deployment readiness (separate from production readiness)

Before calling a runtime upgrade STG-deployable, trace the complete CI path rather than inferring it from a passing migration test:

1. Read the build job's `FILEPATH`, Docker build command/context, matrix variables, branch/MR rules, image destination/tag, and the included deployment trigger's image reference. This identifies the Dockerfile that actually builds and whether the current branch can produce a STG artifact. A feature-branch/MR test pipeline may pass while deliberately skipping image build and deployment.
2. Build the same active Dockerfile locally with the same context. Run the worker/application import and its CLI configuration/report command inside that built image; host imports do not verify the deployed interpreter, libraries, or system packages.
3. Exercise one small deterministic artifact operation inside the image when the runtime produces artifacts. Check that the output is non-empty and inspect basic metadata with the project's or system's media probe. This validates the image's runtime/encoder path, not full business-flow correctness.
4. Inspect what CI tests actually execute. Static manifest/Dockerfile assertions do not prove worker startup, artifact production, registry push, or deployment. Run safe offline tests separately from tests requiring external APIs or credentials; do not call external services just to make a smoke test appear complete.
5. Report STG as a controlled validation target only when the build and image smoke checks pass and CI can publish the expected artifact. Keep production readiness separate. Do not push or deploy unless requested.
6. Label a failure pre-existing only after reproducing it on the target baseline (or proving the same relevant implementation and test behavior there). An unchanged test/source file shows the branch did not edit it, but alone does not prove the failure existed before the branch.

## Review and handoff

Before reporting completion, inspect both tracked and untracked artifacts: `git diff` omits new files, so use `git status --short --branch` and explicitly review new manifests/tests/lockfiles. Keep staging and committing separate from implementation unless requested. Report the branch, changed runtime boundary, exact protected library pin, real build/render evidence, tests and known failures, and whether anything was committed/pushed.

See `references/uv-python-runtime-migrations.md` for the reusable migration checklist and Docker/CI contract example.
