# Datadog upstream-latency and code-attribution reference

Use this reference when a vault incident note must explain a caller error caused by a slow dependency.

## Evidence model

- Confirmed: exact service/environment/window, endpoint, HTTP status, span status, duration, trace ID, version, host, and Datadog URL.
- Correlated: repeated latency/error distribution across traces, resources, hosts, versions, and time buckets.
- Hypothesis: the dependency consumed the caller's timeout or latency budget, but the application exception/timeout mapping is not directly observed.
- Unverified: CPU/memory saturation, deployment causality, or a source-code line without metrics, change events, logs, or repository evidence.

## Query sequence

1. Resolve the canonical APM service identity; do not assume the user's shorthand is the Datadog service tag.
2. Search caller error spans and select a trace ID.
3. Retrieve the full trace, narrowing or using service-entry spans if it is too large.
4. Identify the slowest child span and its direct upstream/downstream relationship.
5. Aggregate caller, upstream, and datastore spans by resource/status with count, p95, and average duration.
6. Search raw upstream spans for error type/message/stack, but also inspect slow `status:ok` spans.
7. Query infrastructure metrics for both services: CPU usage and limit, memory usage and limit, CPU load, throttling, restarts, and pod/host distribution.
8. Search change/deployment events and application logs independently; a missing result is a limitation, not proof of no change or no exception.
9. Map span resources to source only through indexed code-location data or the correct repository at the deployed commit. A span resource or method name alone is not a line-level attribution.

## Interpretation rules

- HTTP 200 from an upstream does not rule out causality when upstream duration is near or above the caller's timeout budget.
- A datastore `status:ok` span can still explain a caller HTTP 500 if the caller fails while waiting or while handling the late response.
- Multiple upstream hosts and a shared resource/query pattern support a dependency-wide issue; one host supports a host-local hypothesis.
- Request rate is workload context, not server load. Report CPU/memory only from actual metrics.
- Replica counts, HPA settings, and resource requests/limits are deployment capacity context, not observed utilization.
- Do not attribute an unrelated endpoint's stack trace to the incident just because it uses the same datastore or library.

## Vault note checklist

- [ ] Fixed UTC window and environment recorded.
- [ ] Caller, upstream, and datastore chain labeled.
- [ ] Representative trace ID and deep link recorded.
- [ ] Counts, p95, average, status, and resource names recorded.
- [ ] Multi-host/version/time correlation checked.
- [ ] CPU/memory/load evidence separated from request/latency evidence.
- [ ] Metrics unavailability recorded if applicable.
- [ ] Exact source line included only when independently proven.
- [ ] Candidate code sections labeled as inspection targets, not causes.
- [ ] Credentials, tokens, connection strings, and unrelated stack details redacted.
