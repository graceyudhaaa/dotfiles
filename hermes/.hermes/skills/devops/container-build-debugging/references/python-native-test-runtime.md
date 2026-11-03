# Python test failures from missing native shared libraries

Use this when pytest fails during import or collection with a missing `.so` file, especially in minimal Debian/Bookworm containers.

## Diagnosis

- Treat `ImportError: libNAME.so... cannot open shared object file` as a native runtime dependency failure first, not as evidence that the Python package is absent.
- Identify the importing package/module from the traceback. Qt bindings and GUI-enabled OpenCV wheels load native libraries during import.
- Map the missing SONAME to its Debian package, then inspect the application runtime Dockerfile for the intended OS dependency set. For example, `libglib-2.0.so.0` is provided by `libglib2.0-0`; `libGL.so.1` is provided by `libgl1`.
- Keep the CI test image's native runtime dependencies aligned with the application image. Install them before pytest collection; do not mask the issue by skipping unrelated tests that import the same production modules.

## Verification

1. Reproduce with the exact CI base image, Python version, lockfile, and pytest command.
2. Confirm the failure before the OS packages are installed when feasible.
3. Install the Debian runtime packages in an ephemeral container and run `uv lock --check`, `uv sync --frozen --dev --no-install-project`, then the exact pytest command.
4. Run quality gates separately and report them separately from tests.
5. Add a focused static contract test for critical OS packages when the CI job uses a minimal image, so later edits cannot silently remove them.
6. Parse the CI YAML and inspect the rendered script command; multiline folded YAML can change how shell commands are executed.

Do not claim the full GitLab pipeline passed based only on a local test run. State whether verification used the exact CI image, the repository's local environment, or the actual GitLab runner.
