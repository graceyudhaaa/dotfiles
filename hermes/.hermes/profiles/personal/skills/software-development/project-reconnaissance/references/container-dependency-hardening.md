# Container and Dependency Contract Hardening

Use this recipe when a repository has Docker, CI, and lockfile drift that can be verified without running a container or contacting a cloud provider.

## Contract-first workflow

1. Add a focused static test before changing production configuration. Read the Dockerfile, CI file, and `pyproject.toml`/lockfile as text or structured data. Assert the required copy paths, secret mechanism, absence of credential `ARG`/`ENV` layers and credential build args, and dev dependency declarations.
2. Run only the focused test and record the expected RED result. Fix test bugs before implementation; a regex that fails because it does not span a continued Docker `RUN` instruction is not meaningful RED.
3. Implement the smallest contract-preserving change. For private package credentials, use BuildKit secret mounts in the install `RUN`; read secrets from `/run/secrets/<id>` only for the install process. In CI, use `DOCKER_BUILDKIT=1 docker build --secret id=<id>,env=<existing-ci-variable>` and never interpolate secret values into `--build-arg` or Dockerfile `ARG`/`ENV` instructions.
4. Keep image responsibilities explicit. For a slim inference image, keep the main dependency set inference-only and put exporter/training-heavy packages in an optional extra or dependency group. Implement separate Docker targets (for example `inference` and `retraining`) from a shared runtime base; install the committed lockfile export with `uv export --locked --no-dev --no-extra <training-extra> --no-emit-project` for inference and the corresponding `--extra <training-extra>` export for retraining. Copy only files required by the container runtime: SageMaker `ProcessorBuilder` may upload task code separately, so do not blindly copy pipeline orchestration code into the image. Regenerate the lockfile with `uv lock` when `uv` is available, then run `uv lock --check`.
5. When CI publishes both targets, use distinct immutable/versioned and stable tags (for example `<version>` and `<version>-retraining`) and configure consumers explicitly so inference pipelines cannot accidentally select the heavy image. Assert the tag/config split in a focused static contract test.
6. Run offline checks: focused tests, the repository suite if available, `compileall`, structured TOML/YAML parsing, and `git diff --check`. Docker BuildKit `buildx build --check --target <target>` is useful syntax/static evidence, but is not an image build; do not substitute it or any Docker/AWS command for a credentialed build, push, or cloud execution when those are out of scope.

## Verification and commit boundaries

In a shared working tree, inspect status before staging, stage an explicit allowlist, and verify `git diff --cached --name-status` immediately before committing. Confirm the commit with `git diff-tree --no-commit-id --name-status -r HEAD`; do not use `git add -A`.

When a focused smoke check is needed in addition to the canonical tests, create a temporary script with `tempfile.NamedTemporaryFile(prefix="hermes-verify-", suffix=".py", delete=False)`, run it from the repository with the project interpreter, print an explicit `AD_HOC_VERIFY_PASS: <contract>` marker and exit code, then clean it up in a separate command. Report it as ad-hoc verification, not as a replacement for the canonical suite. See the parent skill's ad-hoc verification guidance for the general probe pattern.
