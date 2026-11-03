# Datadog post-deployment identity triage

Use this sequence when a just-deployed service appears absent in Datadog:

1. Query the exact expected APM identity, for example `service:pricing env:prod`.
2. If empty, query the product/service name without `env`.
3. Query logs with `extra_fields` for `service`, `env`, `version`, `host`, and Kubernetes fields. This distinguishes an absent service from telemetry emitted under another environment.
4. Do not treat a zero-result deployment/change-story query as proof that no deployment occurred; integrations may not emit change stories.
5. Confirm the candidate version from an actual span or log before calculating request rate, status/error rate, or latency.
6. Report the state as inconclusive when only another environment is visible. A matching staging version is not evidence about production.

Evidence pattern:

- Expected: `service:<name> env:<prod-tag>`
- Discovered: exact service/env/version from raw logs or spans
- Gates: traffic, 2xx/4xx/5xx, p95 latency, restarts/crash loops, version match
- Decision: healthy/canary/hold/inconclusive

Never turn an empty query into a zero-error claim.