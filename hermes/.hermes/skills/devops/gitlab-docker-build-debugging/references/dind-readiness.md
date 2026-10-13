# GitLab DinD readiness verification

Use this when a GitLab job fails immediately at `docker build` with a connection error to port 2375.

## Evidence-first checks

1. Confirm the job commit and branch before retrying:
   - `CI_COMMIT_SHA`
   - `CI_COMMIT_REF_NAME`
   - Docker client image and DinD service image
   - `DOCKER_HOST`
   - `DOCKER_TLS_CERTDIR`
   - service alias and any DinD command flags
2. Distinguish startup race from wrong endpoint:
   - A startup race usually succeeds after waiting for the service.
   - A wrong endpoint fails every probe; inspect runner executor/networking and the service alias.
3. Compare a known-working sibling CI file and its history, not only its current YAML. A sibling using `localhost:2375` can be valid under a particular runner topology; it is not a universal DinD rule.

## Bounded readiness probe

Place the probe in `before_script` before `docker build` and before any operation that requires the daemon:

```yaml
- |
  for attempt in $(seq 1 90); do
    if docker info >/dev/null 2>&1; then
      echo "Docker-in-Docker is ready after ${attempt}s"
      break
    fi
    if [ "$attempt" -eq 90 ]; then
      echo "Docker-in-Docker did not become ready after 90s"
      docker info || true
      exit 1
    fi
    sleep 1
  done
```

Keep the timeout finite and emit the final `docker info` output. Add a lightweight CI contract test when the real runner is unavailable; this proves the YAML contains the probe but does not prove the remote service can start.

## Standard topology fallback

For an isolated Docker executor, prefer:

```yaml
services:
  - name: docker:24.0.9-dind
    alias: docker
    command: ["--tls=false"]
variables:
  DOCKER_HOST: tcp://docker:2375
  DOCKER_TLS_CERTDIR: ""
```

Do not change `localhost` to `docker` (or vice versa) solely from convention. Validate the runner topology and a sibling that actually succeeds.