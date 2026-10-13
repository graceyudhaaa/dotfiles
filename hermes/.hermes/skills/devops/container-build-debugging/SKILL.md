---
name: container-build-debugging
description: "Use when Docker/CI builds fail. Verify source and runner."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux]
metadata:
  hermes:
    tags: [docker, buildkit, gitlab-ci, apt, containers, ci-debugging]
---

# Container Build Debugging

## Purpose

Diagnose Docker and GitLab CI image-build failures from evidence rather than repeatedly changing the Dockerfile. The central rule is: a build log is evidence about the Dockerfile and commit actually used by the runner, not necessarily the current checkout.

## Workflow

1. Preserve the exact failure.
   - Record the failing stage, Dockerfile line, base image, repository, package-manager command, and exit code.
   - Distinguish the primary failure from secondary cancellations and warnings. A canceled parallel step and missing Git metadata are not necessarily the cause of an `apt-get` exit 100.

2. Verify the build context and runner before changing source.
   - Inspect the local branch, `HEAD`, remote branch SHA, and working-tree status.
   - Search the checked-out Dockerfile and CI configuration for the failing image/repository string.
   - Compare the SHA shown by GitLab with the commit containing the proposed fix.
   - If the log contains a removed value such as `bullseye`, while current and remote Dockerfiles contain only `bookworm`, treat the likely cause as an old manually retried pipeline, wrong branch/project, or stale build context—not as an unresolved Dockerfile defect.
   - Compare local and CI execution paths explicitly: builder image, DinD/service image, Docker client/server versions, cache settings, and `--pull`/`--no-cache` behavior. A successful local build followed by a CI-only failure is evidence to investigate the runner/cache first, not permission to modify the Dockerfile immediately.
   - If the repository's base image and APT layer succeed locally, prefer refreshing/upgrading the CI builder and reproducing with the same builder settings before adding Dockerfile workarounds.

3. Isolate the failing layer.
   - For Debian APT failures, identify the distribution from the base image and inspect all configured repositories in that image.
   - An expired `Release` file means APT metadata validation failed before package installation; changing the package list will not solve it.
   - Prefer a maintained Debian variant consistently across multi-stage images rather than bypassing signature/date validation with insecure APT flags. For floating or patch tags, first refresh the CI builder with `docker pull`/`docker build --pull`; use a digest only when reproducibility or supply-chain policy requires it, not as the default response to a CI-only cache problem.
   - For `NO_PUBKEY` failures on an otherwise supported Debian release, test a fresh patch-level language image explicitly (for example, `docker pull python:3.13.14-slim-bookworm` followed by `docker run ... apt-get update`). If the fresh patch image succeeds while the floating tag fails, pin the patch-level tag and add a static contract test for that exact tag. Never “fix” this class of failure by disabling APT signature verification or allowing unauthenticated packages.
   - Keep build and runtime stages on the same Debian family unless there is a documented compatibility reason not to.
   - Reproduce the fix with the same builder image and Docker client/server family used by CI, then verify the APT layer completes before running application tests.
   - Separate CI daemon failures from image-layer failures: once a sibling/parallel Docker job can build and push successfully, stop changing DinD topology and diagnose the failing Dockerfile instruction.
   - For commands executed in a derived image, verify the required executable in the actual base image, not only in the source Dockerfile. For example, Django `compilemessages` requires GNU `msgfmt` from the `gettext` package.
   - Treat mutable private tags such as `webservice-base:latest` as runtime evidence, not source proof: the base Dockerfile may declare a package that the registry tag used by the downstream job does not contain. If the base rebuild cannot be guaranteed before the downstream job, install the narrowly required tool in the derived stage and add a static contract test; separately plan immutable base tags or explicit job dependencies for long-term reproducibility.

4. Add a focused regression contract before editing.
   - For Dockerfile-only fixes, a lightweight static test is appropriate when Docker credentials or a private registry prevent a full build.
   - Assert the exact base-image tags and absence of the retired distribution.
   - Run the test RED before the Dockerfile change, then GREEN afterward.

5. Implement the smallest fix.
   - If the defect is CI-only and the Dockerfile succeeds with a fresh local base image, change CI first: use a supported, organization-approved Docker client/DinD pair, refresh the base image (`--pull`), or clear the stale runner cache.
   - Upgrade the CI client and DinD service together; do not change only one side or guess a private-registry tag without confirming it exists and is approved.
   - When the user asks to try an upgrade based on prior successful experience, treat it as a bounded mitigation, not a proven root cause. Compare several active sibling CI configurations and recent history; prefer an exact, approved version pair used by comparable jobs. Verify both image tags can be pulled where possible, preserve existing `DOCKER_HOST`, service alias, and TLS settings unless runner evidence justifies changing them, and add a contract test that keeps client and daemon versions aligned.
   - Before claiming the fix is CI-validated, inspect `rules`/workflow conditions to confirm the pipeline actually schedules the image-build job. If merge-request pipelines skip it, state that the MR checks do not exercise DinD; wait for an authorized pipeline on a matching branch or merge before treating the build as verified. Do not broaden build/push rules solely to force a test.
   - Change the Dockerfile only when the same failure reproduces with the refreshed/current builder or when the base image itself is demonstrably defective.
   - Do not bundle unrelated dependency, security, or CI refactors into an incident fix.
   - Preserve private-index credential handling and never print credential values.

6. Verify in layers.
   - Run the focused contract test, repository tests, `git diff --check`, and a Dockerfile/build-context inspection.
   - Run a real `docker build` only when required registry credentials are available; report a skipped build honestly rather than treating static verification as proof of image execution.
   - If the local build cannot reach a private index or private registry, that is a separate limitation from an APT-layer fix; report the exact authentication boundary rather than treating a static pass as a real image-build pass.
   - When a focused test needs Django imports, provide the minimal environment variables expected by settings so the test exercises the intended contract instead of failing during unrelated configuration import.
   - After commit, verify the commit SHA and changed paths with `git show`/`git diff-tree`.

7. Retry the correct CI execution.
   - Do not retry a failed job from the old pipeline when the Dockerfile fix is in a newer commit.
   - Create a new pipeline from the fix commit or manually start the job against that commit.
   - If the new job still logs the old image/repository, inspect the job checkout SHA and project/branch before making another source change.

## CI Test Import Failures from Native Dependencies

When tests fail during collection with a missing shared object (`ImportError: libNAME.so...`), trace the importing module and treat the failure as a native runtime dependency issue before changing Python dependencies or test selection. Compare the minimal CI test image with the app's runtime Dockerfile, map the SONAME to its OS package, and install the required runtime libraries before pytest starts. Add a static CI contract test for critical libraries, then reproduce in the exact CI image and run the exact test command. Keep test, lint/type, and YAML validation results distinct. Do not claim a GitLab pipeline passed when only local or container reproduction ran. See `references/python-native-test-runtime.md` for Debian package mapping and a verified container-validation sequence.

## Private Registry CI Base Images

When replacing a public CI or Docker base with a private organization image, authenticate and pull the exact candidate tags before editing. Inspect Python, uv, and required native shared libraries in each image; do not infer included OS packages from a tag name. Keep required apt installs when the chosen CI image lacks them. Reproduce the full CI setup and test/quality commands inside the selected image. For Debian `NO_PUBKEY`/unsigned `InRelease` failures, capture the image digest, architecture, repositories, and keyring package, then run the exact `apt-get update` and package-install command in a fresh container. `--pull` refreshes mutable tags; it does not repair an image with an incomplete keyring. Never bypass signature checks or bootstrap a missing trusted key from the same unverified repository. See `references/debian-apt-keyring.md` and `gitlab-docker-build-debugging` for GitLab-specific source/cache diagnostics.

Before pushing a fix, fetch the intended target and confirm whether the originating MR is already merged. If merged, create a follow-up branch from the current target instead of extending the stale source branch; follow `gitlab-mr-delivery` for branch and MR read-back.

## Python/uv Runtime Migration Verification

When migrating a Python service image to Python 3.13 and uv, treat the migration as three separate contracts: dependency resolution, image construction, and application/test execution. Read the repository manifest, lockfile, Dockerfile, and test configuration before editing. Prefer `uv sync --frozen` in the image so the build is reproducible; use `--no-dev` for the production image and install dev dependencies only in an ephemeral test container or a dedicated test stage.

For compiled Python dependencies, inspect build requirements from the actual build log. Packages such as `mysqlclient` may require both a compiler/database development headers and `pkg-config`; add the smallest missing system package to the image rather than switching package managers or bypassing compilation.

After building, verify the interpreter and Django/app import path inside the image. If the image's `PATH` points at `/code/.venv/bin`, invoke commands with `uv run ...` or activate that environment explicitly; running bare `python` after `uv sync` can accidentally use the system interpreter. Supply only non-secret test configuration required by the application, using the variable names found in source (for example, service-host variables rather than guessed names).

Run the canonical test command in the container and separately run the applicable suite with external-integration tests excluded only when their prerequisite service is intentionally absent. Report both results. A passing subset is not full-suite green. If tests patch a different call seam than production code uses (for example, patching `requests.request` while code calls `Session.request`), report that as a test-harness defect rather than disguising it as a migration pass.

See `references/python-uv-image-migration.md` for the reusable build/test command sequence and evidence checklist.

## Debian APT Release Expiry Pattern

A failure such as:

```text
E: Release file for http://deb.debian.org/debian-security/dists/bullseye-security/InRelease is expired
```

indicates that the image is using an obsolete Debian release whose security metadata is no longer valid at the runner's current time. The durable remedy is to move to a supported Debian base image, for example Bookworm, and use that family consistently:

```dockerfile
FROM python:3.12-slim-bookworm AS base
FROM python:3.12.6-slim-bookworm AS runtime
```

Do not solve this by disabling validity checks, accepting unauthenticated packages, or deleting repository metadata before `apt-get update`; those approaches hide a repository lifecycle problem and weaken supply-chain verification.

## GitLab/BuildKit Evidence Rules

- `buildx: git was not found` is usually a provenance warning, not the cause of an APT failure.
- `CANCELED` steps after the failing layer are downstream/parallel fallout unless their own error is shown.
- The Dockerfile line number identifies the instruction in the runner's build context, so pair it with the job's checkout SHA.
- Docker layer cache cannot explain a log that still uses a base-image tag removed from the actual Dockerfile; first prove which source revision was sent to the builder.
- A successful Dockerfile contract test proves source intent only. It does not prove the GitLab runner used that source or that private dependencies can be downloaded.

## Supporting reference

See `references/gitlab-docker-context-verification.md` for the exact stale-pipeline investigation checklist and command sequence.
