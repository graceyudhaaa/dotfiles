# Datadog STG Deployment and Bounded Load Validation

Use this procedure when validating a newly deployed staging service and recording evidence against a Jira-backed vault ticket.

## Preflight

- Fetch the Jira issue and inspect all canonical vault notes before editing.
- Resolve the exact Datadog service through the service catalog. Keep gateway, backend, and site-specific service identities separate.
- Define an explicit UTC window and record the environment, cluster, namespace, deployment, version, endpoint, and test boundary.
- Query deployment/change stories, recent spans, and logs before load. A failed provider lookup is a limitation, not proof of no change.
- Confirm readiness for live STG traffic. Do not run production traffic or mutate external state.

## Bounded test contract

- Fixed concurrency and duration; use a conservative default such as 10 workers for 60 seconds unless the ticket specifies otherwise.
- Use a health/readiness endpoint for availability and a known-safe authenticated business request only when business-path validation is required.
- Reuse a non-mutating, valid fixture payload. Load headers/secrets at runtime and never persist them.
- Stop criteria: unexpected 5xx/error growth, transport failures, elevated latency, readiness loss, or evidence of downstream writes/side effects.

## Load-harness correctness

- Keep the concurrency contract explicit: start exactly N worker loops, have each worker issue requests only until a shared monotonic deadline, then stop submitting new work and join workers. Do not continuously enqueue futures and wait for them after the nominal duration; queued or hung requests can extend the run and invalidate the window.
- Bound each request timeout below the test duration, and report transport timeouts separately from HTTP responses. If the harness itself times out while draining or joining work, discard that run as an invalid measurement and rerun with the corrected worker/deadline model.
- Preserve the actual elapsed duration and request count. A nominal 60-second profile is not evidence that the run lasted 60 seconds if cleanup extended it materially.

## Interpreting no-response results

- If every request is a transport timeout and the matching post-test Datadog APM/log window contains zero backend telemetry, classify the result as an access, routing, or telemetry-ingestion blocker—not as backend capacity, latency, or application-error evidence.
- Verify the runner's VPN/network path, approved staging access method, DNS/TLS/proxy behavior, and endpoint layer before repeating. A public gateway URL may not reach the backend service directly.
- Keep the failed load result, the absence of telemetry, and the resulting uncertainty explicit in the ticket; leave capacity and business-path acceptance criteria unchecked.

## Evidence to collect

Record:

- request count, completed count, HTTP status breakdown, application errors, transport errors;
- throughput and latency minimum/mean/p50/p95/p99/maximum;
- concurrency, duration, endpoint, method, payload class, and test timestamp in UTC;
- deployed version and host/pod distribution where available;
- pre/post Datadog log, span, metric, and deployment explorer URLs;
- limitations such as sampled/truncated spans, empty logs, unavailable resource metrics, or failed change tracking.

Do not call a gateway health test a backend stress test. Explain the layer exercised by every endpoint. A successful health test plus a single authenticated smoke request is bounded availability/contract evidence, not proof of sustained authenticated business-path capacity.

## Vault update pattern

Use a dated `Latest Update` section in the canonical `DWH-<number> ...` note. Include:

1. Jira status and direct link;
2. deployment identity and exact UTC window;
3. test contract and measured results;
4. Datadog links and representative version/resource evidence;
5. explicit verified / reported / planned labels;
6. acceptance checklist changes supported by evidence;
7. limitations, follow-ups, and the side-effect boundary.

Read back every changed note. Never record client IDs, secrets, authorization headers, or secret-store paths containing sensitive values.