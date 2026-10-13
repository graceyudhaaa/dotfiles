# Runtime-upgrade evidence checklist

Use this when a task asks for deployment proof and links rather than code changes.

## Evidence sequence

1. Resolve the canonical task key and service repository.
2. Read task activity/comments for authoritative MR, merge-commit, deployment-job, health-check, and API-verification URLs.
3. Confirm the cited merge commit exists locally or through the remote repository, and identify the target branch and deployed environment.
4. Inspect CI/deployment configuration for the service name, environment, image tag, runtime base image, and downstream deployment job.
5. Read back deployment status from the deployment job when credentials permit. Keep a job URL as execution evidence, not as proof of application health.
6. Preserve exact health/API evidence: endpoint, timestamp, environment, status code, and whether credentials/payloads were redacted.
7. Build Datadog links only after resolving the actual service and environment names. Use URL-encoded query filters and a bounded time window around deployment. Mark links as `filtered view` unless Datadog data was actually queried and matched to the deployment.

## Claim boundaries

- MR URL: proves a repository review object exists only when read back from GitLab or authoritative task activity.
- Merge commit: proves the change reached the named Git branch, not that a runtime deployed.
- Deployment job: proves a deployment workflow ran when the job result is read back; it does not prove service health.
- Health/API check: proves the specific check at the recorded time; it does not prove all endpoints or production rollout.
- Datadog service/log/APM link: provides an investigation entry point. It becomes deployment evidence only when the matching service, environment, version/commit, timestamp, and relevant event/log/trace are read back.

## Link patterns

GitLab project path:
`https://gitlab.com/<group>/<subgroup>/<project>`

MR:
`<project>/-/merge_requests/<iid>`

Commit:
`<project>/-/commit/<sha>`

Deployment job:
`https://gitlab.com/<deploy-project>/-/jobs/<job-id>`

Datadog links should use the organization’s actual Datadog site and service route. Typical investigation views are:

- APM service: `/apm/services/<service>?env=<env>`
- Logs: `/logs?query=service%3A<service>%20env%3A<env>&from_ts=<unix>&to_ts=<unix>&live=false`
- APM traces: `/apm/traces?query=service%3A<service>%20env%3A<env>&from_ts=<unix>&to_ts=<unix>&live=false`
- Deployment tracking: `/deployment-tracking?query=service%3A<service>%20env%3A<env>`

Do not substitute a guessed service name for the CI application name without checking runtime configuration, Helm values, deployment manifests, or existing Datadog tags.