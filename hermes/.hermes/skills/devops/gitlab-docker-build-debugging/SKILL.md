---
name: gitlab-docker-build-debugging
description: "Use when GitLab Docker builds fail. Check source and APT."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux]
metadata:
  hermes:
    tags: [gitlab, docker, ci, buildkit, apt, debian, stale-checkout]
---

# GitLab Docker build debugging

Use this skill for GitLab CI Docker build failures, especially when the build log appears inconsistent with the repository's current Dockerfile or when `apt-get update` fails inside a base image.

## Core rule

Prove which source revision and Dockerfile the runner built before changing package repositories, disabling cache validation, or adding workarounds. A manually retried GitLab job can build an older commit even after the branch has been fixed.

## Investigation sequence

1. Capture `CI_COMMIT_SHA`, `CI_COMMIT_REF_NAME`, pipeline/job IDs, Dockerfile path, and build context.
2. Compare repository and remote state:
   ```bash
   git rev-parse HEAD
   git status --short --branch
   git ls-remote origin refs/heads/<branch>
   git show HEAD:Dockerfile | grep '^FROM '
   git grep -n 'bullseye\|bookworm\|trixie' HEAD -- Dockerfile .gitlab-ci.yml
   ```
3. Compare those values to the failing log. If the log contains a base tag absent from current `HEAD`, create a new pipeline from the corrected commit rather than retrying the historical job.
4. Add or retain a pre-build diagnostic:
   ```yaml
   - echo "Building commit: ${CI_COMMIT_SHA}"
   - git rev-parse HEAD || true
   - grep '^FROM ' Dockerfile
   - test -z "$(grep -n bullseye Dockerfile || true)"
   ```
5. Only after source parity is proven, investigate BuildKit cache and base-image freshness. `docker build --pull --no-cache ...` cannot repair an old checkout. If the MR target advances after the fix, rebase the feature branch onto the fetched target ref, rerun the Dockerfile/CI contract and focused tests, then push the rewritten branch with `--force-with-lease`; verify the MR still points from the feature branch to the intended target.

6. Validate the Docker service topology, not merely the image versions. For the Docker executor, an isolated `docker:dind` service should be given an explicit `alias: docker`, port-2375 clients should set `DOCKER_HOST: tcp://docker:2375` and `DOCKER_TLS_CERTDIR: ""`, and the service should be started with `command: ["--tls=false"]` when TLS is intentionally disabled. A sibling repository using `localhost:2375` is not proof that it is correct: inspect its runner/executor assumptions and commit history, especially if the failing job uses the same service topology. Keep the readiness probe after login and before `docker build`.

7. Compare multiple non-specialized CI examples before selecting a local pattern. Prefer the repeated, internally consistent service-host/alias pattern over one analogous file that contradicts the standard topology. Record whether the comparison is source evidence only; it does not prove the remote runner can build or push.

8. Treat an immediate `Cannot connect to the Docker daemon at tcp://...:2375` failure as a DinD readiness/topology problem before changing the Dockerfile. Add a bounded `docker info` retry loop before `docker build`, with diagnostics and a hard failure after the timeout. A known-working sibling may use `localhost:2375` with the same runner setup; preserve that only when its CI history and executor topology are comparable. Otherwise use the standard service alias (`docker`) and explicit `command: ["--tls=false"]`. The reusable probe is documented in `references/dind-readiness.md`.

## Debian APT failures

An expired `bullseye-security` Release file means the image uses obsolete Debian metadata. Prefer a maintained base, keeping build and runtime stages on the same Debian family:

```dockerfile
FROM python:3.12-slim-bookworm AS base
FROM python:3.12.6-slim-bookworm AS runtime
```

Add a static contract test for expected base tags and rejection of the obsolete release. Do not use `Acquire::Check-Valid-Until=false` as the normal fix.

## Missing Debian archive keys

For errors containing `NO_PUBKEY` and `The repository ... InRelease is not signed`, do not normalize the failure by installing `debian-archive-keyring` with `--allow-unauthenticated` or by leaving `--allow-insecure-repositories` in the production Dockerfile. That bootstraps trust from the repository whose signatures are currently being rejected and weakens package provenance. First verify the actual base-image digest/tag, its embedded APT keyring, the runner clock, configured repository URLs, and whether a stale/corrupted base-image cache is involved. Prefer refreshing to a maintained official base image and rebuilding with `--pull`; use an explicit trusted keyring only when it is delivered through an independently trusted image/package source and approved by the repository's supply-chain policy. An `APT::Update::Post-Invoke` cleanup error can be secondary fallout from the failed update; preserve the first signature-validation error as the root cause.


For the stale-checkout and expired-APT diagnostic transcript, see `references/stale-context-and-apt.md`.

## Pitfalls

- Retrying an old manual job does not consume the latest branch commit.
- `--no-cache` cannot change the Dockerfile in the build context.
- A missing-git BuildKit warning is separate from APT exit code 100.
- A static Dockerfile test does not prove dependency installation, image push, or deployment.
