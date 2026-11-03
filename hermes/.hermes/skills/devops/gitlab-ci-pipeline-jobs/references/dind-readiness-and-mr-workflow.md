# DinD readiness and safe MR workflow

## Tested DinD readiness pattern

Use this in `before_script` for Docker build templates:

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

The original failure mode was a job log ending at:

```text
$ timeout 30 sh -c 'until docker info >/dev/null 2>&1; do sleep 1; done'
Terminated
ERROR: Job failed: command terminated with exit code 143
```

That proves the job failed during DinD readiness, before AWS login, ECR authentication, Docker build, or application execution. If the extended probe still fails, the next investigation is the runner's privileged configuration and DinD service logs; do not infer a Dockerfile or model failure.

## Safe MR description submission with curl

When creating/updating an MR through the GitLab API, Markdown backticks in a shell double-quoted argument trigger command substitution. Use a file instead:

```sh
cat > /tmp/mr-description.md <<'EOF'
## Summary

Use `docker info` diagnostics when DinD startup fails.
EOF

curl --request PUT \
  --header "PRIVATE-TOKEN: ${GITLAB_TOKEN}" \
  --data-urlencode "description@/tmp/mr-description.md" \
  "https://gitlab.com/api/v4/projects/${PROJECT_ID}/merge_requests/${IID}"
```

Read the MR back after creation/update and verify the stored description, IID, state, source branch, target branch, and head SHA.
