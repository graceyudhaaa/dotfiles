# Container APT Signature Failures During Python Image Builds

## Symptom

A CI Docker build refreshes a Python base image successfully, then fails at `apt-get update` with messages such as:

```text
NO_PUBKEY <key-id>
The repository 'http://deb.debian.org/debian bookworm InRelease' is not signed.
```

This is an APT repository-authentication failure inside the container. It is not automatically fixed by pulling a newer Docker image.

## Diagnostic split

1. Record the exact base-image tag and resolved digest from CI.
2. Reproduce that digest locally, not merely the tag:

```bash
docker pull python:3.13-slim-bookworm
docker run --rm python:3.13-slim-bookworm apt-get update
```

3. Inspect the image's APT source files and the `Signed-By` keyring. Compare the local result with CI.
4. If the same digest succeeds locally but CI receives `NO_PUBKEY`, suspect the CI network's HTTP mirror, transparent cache, or proxy serving repository metadata signed by a key absent from the image.

Keep these causes separate:

- `docker pull` / `docker build --pull`: refreshes image layers.
- `debian-archive-keyring`: controls which Debian archive signatures APT trusts.
- `http` versus `https`: controls which network/proxy path serves repository metadata.

## Safe mitigation

When the failure is specific to the HTTP repository path, rewrite Debian source URLs to HTTPS before `apt-get update`, preserving normal signature verification:

```dockerfile
RUN sed -i 's|http://deb.debian.org|https://deb.debian.org|g' /etc/apt/sources.list.d/debian.sources && \
    apt-get update && \
    apt-get install -y ...
```

Verify the source-file path against the exact base image; do not assume every Debian-derived image uses the same APT layout.

Then exercise the real Dockerfile build far enough to pass the previously failing layer:

```bash
docker build --pull -t migration-verification .
```

## Security constraints

Do not resolve missing archive keys by disabling trust checks. Avoid:

- `trusted=yes`
- `Acquire::AllowInsecureRepositories=true` as a production workaround
- removing `Signed-By`
- globally disabling APT signature verification

If HTTPS fails with the same key errors, the issue is likely an approved-mirror or runner-network problem. Use the organization's trusted Debian mirror or update its proxy/mirror configuration rather than weakening image verification.

## Evidence reporting

Report each layer separately:

- Base image pull: pass/fail and digest.
- APT update/package install: pass/fail and transport used.
- Remaining image build: pass/fail/timeout.

A timeout during dependency installation or final image export must not be reported as an APT signature failure, and a successful local build must not be reported as remote CI-green until the pipeline is rerun.
