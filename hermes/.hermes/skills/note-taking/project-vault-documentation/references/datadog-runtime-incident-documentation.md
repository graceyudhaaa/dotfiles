# Datadog Runtime Incident Documentation

Use this reference for a service-error investigation that must become durable Obsidian evidence.

## Investigation sequence

1. Establish the exact UTC window. If the request says "last 24 hours," capture explicit start and end timestamps rather than only writing a relative expression.
2. Resolve the canonical Datadog service identity with service/entity discovery. Search the user's shorthand only as discovery; query the exact returned service name. Record related services such as workers separately.
3. Load the relevant Datadog guides before query tools. In particular, load `datadog/ddsql` before DDSQL/log-analysis calls and use the investigation/change-tracking guides for RCA work.
4. Run independent evidence queries in parallel:
   - raw log search/patterns for exception text and stack traces;
   - APM span aggregation for error count by endpoint/status and latency percentiles;
   - raw failing spans for representative trace IDs and metadata;
   - change tracking for deployment/configuration/Kubernetes/database/watchdog events;
   - incident search for declared incidents.
5. For an observed failure, retrieve at least one full representative trace. Inspect the service chain, dependency status codes, dependency durations, versions, hosts, and error fields. If the trace is large, parse the persisted result programmatically rather than re-requesting it or copying the entire payload into the note.
6. Quantify onset and blast radius: hourly or interval error counts, deployed version, host distribution, endpoint/resource, total request volume, and p95/average durations for the primary and implicated dependency services.
7. Form the RCA only when timing and mechanism align. Phrase it as confirmed, likely, or unconfirmed. A slow dependency plus a caller 5xx supports a likely latency-driven mechanism, but does not prove the application's timeout/error mapping without the exception or code path.
8. Treat successful dependency spans as evidence against that dependency returning an HTTP failure, not as evidence that the dependency was healthy. A dependency can return HTTP 200 while consuming most of the caller's timeout budget.
9. If logs are empty, state that no application exception/stack trace was confirmed. If change tracking or incident search fails, record the tool/API limitation and do not turn it into "no deployment" or "no incident."

## Documentation shape

Include:

- title/frontmatter with service, related service, environment, UTC window, and status;
- executive summary with error volume and confidence level;
- error volume/distribution and onset evidence;
- latency/dependency chain with units and query scope;
- representative trace ID and direct trace link;
- exact Datadog explorer links for errors, dependency spans, and logs;
- checks/limitations, including absent logs or unavailable change data;
- concrete follow-ups that distinguish application code, dependency health, and deployment correlation.

Do not copy credentials, request bodies, secret values, full private payloads, or unnecessary host/container identifiers into the vault. Keep nonsecret service names, versions, endpoint names, timestamps, counts, and trace IDs when they support reproducibility.

## Verification checklist

- [ ] Canonical service identity is recorded.
- [ ] UTC start/end timestamps are explicit.
- [ ] Counts and percentiles are tied to a stated query/window.
- [ ] At least one representative trace link resolves from the returned Datadog metadata.
- [ ] Likely cause is clearly distinguished from confirmed evidence.
- [ ] Empty logs and failed auxiliary lookups are documented as limitations.
- [ ] External side effects and remediation are not marked complete unless independently verified.
- [ ] The final vault note was read back after writing.
