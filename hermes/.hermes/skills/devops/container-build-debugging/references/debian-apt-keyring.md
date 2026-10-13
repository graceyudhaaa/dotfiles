# Debian APT `NO_PUBKEY` failures in Docker CI

Use this checklist when `apt-get update` reports `NO_PUBKEY` and `The repository ... InRelease is not signed` inside a Docker build.

## Diagnose the exact image

1. Record the CI checkout SHA, Dockerfile, full `FROM` tag, build context, Docker client/daemon versions, runner platform, and whether the build uses `--pull` or cache.
2. Pull the exact configured tag locally. Record its digest and OS/architecture; inspect `/etc/apt/sources.list*` and the installed `debian-archive-keyring` package/version.
3. Re-run the failing APT sequence in a fresh container from that exact image. Use the same architecture as CI when known. Run both `apt-get update` and the same `apt-get install --no-install-recommends ...` package list; an update-only pass does not validate the full failing layer.
4. If an approved alternative base exists, repeat the same probe against that exact tag. Compare keyring, repositories, architecture, and digest rather than relying on the image name.

Example probe (substitute the exact CI image and package list):

```sh
docker pull "$BASE_IMAGE"
docker image inspect "$BASE_IMAGE" --format 'id={{.Id}} os={{.Os}} arch={{.Architecture}} digests={{json .RepoDigests}}'
docker run --rm "$BASE_IMAGE" sh -ec '
  dpkg-query -W debian-archive-keyring || true
  apt-get update
  apt-get install -y --no-install-recommends <same-packages-as-CI>
'
```

## Interpret results

- Fresh same-tag APT succeeds while CI fails: check CI checkout SHA, platform, runner cache, and pulled-image digest. Add `docker build --pull` when stale mutable tags are plausible, then create a new pipeline on the fix commit. `--pull` cannot repair a genuinely incomplete keyring.
- Fresh same-tag APT fails but a trusted, approved maintained base passes: move to that base and verify the complete APT layer and Docker build.
- All fresh candidates fail: inspect repository configuration and base-image provenance. Rebuild or replace a deficient base through a trusted image pipeline; do not fetch signing keys from the unverified repository or a public keyserver as an ad-hoc workaround.
- Treat the first signature-validation error as primary. A later APT post-invoke cleanup error is often secondary fallout from the failed update.

Never use `--allow-unauthenticated`, `--allow-insecure-repositories`, `Acquire::AllowInsecureRepositories`, or disabled signature/date checks to make the layer pass. Preserve Debian APT verification.

After changing the base or CI build flags, run the static image contract, exact APT/package-install probe, and a real Docker build with `--pull`. Report those local results separately from the GitLab pipeline result. For follow-up fixes after merge, branch from the freshly fetched target; see `gitlab-mr-delivery`.