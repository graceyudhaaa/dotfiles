# Datadog error-rate RCA pattern

Use this pattern when a named production Error Rate monitor must be investigated and documented.

## Evidence sequence

1. Resolve the canonical service identity with the service catalog. A monitor title may include a suffix such as `-prd`, while APM/metric tags may be `service:<base-name>` and `env:prd`.
2. Read the named monitor definition and copy its exact formula, threshold, and monitor ID. Do not substitute a plausible generic error metric.
3. Query the exact formula for a recent scalar value and a short timeseries window. Report the windows, peak, average, and timestamps; distinguish sparse-point averages from a continuous SLO calculation.
4. Inspect raw error spans for the exception message, HTTP status, route/resource, trace ID, deployment version, pod, namespace, and cluster. Use APM as primary evidence when logs are absent.
5. Search logs separately. An empty log result is a coverage limitation, not evidence of no errors.
6. Query change stories over the incident window. An empty result is inconclusive because deployment/configuration integrations may not emit stories.

## RCA language

State the immediate cause at the strongest level supported by telemetry. For example, a gateway span showing `Connection refused` to a backend service supports: "the gateway could not establish a connection to the backend service, producing HTTP 500." It does not by itself prove whether the backend pods, Service endpoints, listener, readiness state, or network policy caused the refusal. Keep those as follow-up hypotheses unless independently verified.

Capture runtime identity (service, env, version/image tag, route, status, trace ID, pod, namespace, cluster) and redact credentials and request payloads. Link the monitor, query result, representative trace, and explorer search.

## Vault documentation

For an Obsidian incident note, include: monitor formula and threshold; metric values with UTC windows; root-cause statement; deployment/runtime identity; corroborating checks; explicit telemetry limitations; links; and actionable backend/dependency verification steps. Do not mark an incident closed merely because the monitor is currently OK when a recent query still shows a spike.
