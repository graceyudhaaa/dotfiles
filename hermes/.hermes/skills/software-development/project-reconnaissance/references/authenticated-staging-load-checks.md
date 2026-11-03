# Authenticated staging load checks

Use only after explicit user authorization for live STG traffic.

## Preflight

1. Search prior conversation history and the project vault for the exact endpoint, prior profile, approved headers, and credential-retrieval method before asking the user. Check repository routes/config to validate that the historical target still applies. Treat prior test results as dated evidence, not proof of current behavior. Ask only if evidence is genuinely conflicting or a required decision/credential cannot be resolved.
2. Inspect route declarations and application tests to identify a read-only endpoint, its method, auth classes, required payload, and downstream effects.
3. Prefer a health/readiness endpoint for gateway availability. Use an authenticated read-only route when the goal is to validate client-header auth or forwarding. A working unauthenticated health route should be tested without unnecessary credentials.
4. Reuse a documented bounded profile where available; otherwise, if unspecified, ask. A conservative default is 10 concurrent workers for 60 seconds.
5. Verify the credential source is readable when the selected route requires it. Decrypt credentials into process memory only; never print, log, commit, or write them to a temporary file. Do not infer or fabricate credentials.
6. Send exact required headers, including site/tenant headers. Header presence does not prove the endpoint consumes them.

## Execution contract

Collect at least:

- target URL and HTTP method;
- duration, concurrency, and total requests;
- status-code counts;
- transport/timeout errors;
- min, mean, p50, p95, p99, and max latency.

Use bounded per-request timeouts and suppress response bodies. Keep the load generator itself free of application-side retries unless the test explicitly intends to model a client retry policy. Do not use write endpoints or broad unbounded loops as a default stress test. Record request counts, status distribution, transport errors, min/mean/p50/p95/p99/max latency, and UTC start/end. Remove temporary load-test artifacts after execution.

## Correlation

Record the exact UTC start/end window. Query APM/logs for the same service and environment after completion, checking 5xx/error signals and, where available, request volume and latency. Missing spans/logs are an observability gap, not proof that the application received or did not receive requests; state this limitation explicitly.

## Interpretation

- All 2xx responses with no transport errors demonstrate the selected endpoint tolerated the bounded load.
- A health endpoint result primarily demonstrates reachability and serving capacity; it does not establish client authentication, permission checks, downstream forwarding, or business correctness.
- A high p99 or isolated timeout matters even when the status-code success rate is 100%.
- Keep live probe evidence separate from unit tests, static checks, and deployment status.
- Report credentials only as "resolved successfully"; never include values or lengths in user-facing output unless necessary for a non-sensitive diagnostic.
