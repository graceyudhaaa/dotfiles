---
name: distributed-service-incident-investigation
description: "Use when investigating distributed service incidents."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [distributed-systems, incident-response, latency, timeouts, root-cause, apm]
    related_skills: [systematic-debugging, project-reconnaissance]
---

# Distributed Service Incident Investigation

## Purpose

Investigate production error-rate increases across an application, upstream service, and datastore without collapsing latency correlation into an unproven timeout or line-level root cause. Produce an evidence-backed chain from caller to dependency, identify the exact client configuration, and preserve uncertainty where telemetry cannot prove the triggering exception.

## When to use

Use for API → service → database incidents involving elevated 5xx rates, slow dependencies, successful downstream responses, suspected timeouts, or requests for traces, server load, and source-code attribution.

## Required workflow

1. Establish the exact UTC window, environment, canonical service names, endpoint/resource names, deployed versions, and representative trace IDs.
2. Quantify the incident with aggregate APM spans: total requests, error count/rate, p50/p95/maximum latency, status distribution, versions, hosts, and onset time.
3. Retrieve at least one end-to-end trace containing the caller, upstream service, and datastore span. Retrieve a second slow dependency trace when the first is incomplete or sampled.
4. Distinguish four independent facts:
   - downstream HTTP/status outcome;
   - downstream duration and latency distribution;
   - caller-side timeout/deadline or exception;
   - application response/error mapping.
5. Inspect the actual source call and its configuration symbol. Search both repository defaults and deployment/runtime overrides. Do not infer an application timeout from Kubernetes probe `timeoutSeconds`, Helm deployment timeout, ingress defaults, or a downstream span duration.
6. Record timeout semantics, not just the number. For example, a scalar Python `requests` timeout governs connection/read inactivity and is not automatically a total end-to-end deadline.
7. If the caller returns 500 before the configured client timeout while the dependency returns 200, do not call it a client timeout without an exception stack, deadline attribute, proxy evidence, or verified runtime override. Inspect the entire post-call pipeline and broad exception handlers; parsing, mapping, later dependencies, and scoring may map to the same 500.
8. Assess server load separately from request latency. Query CPU, memory, limits, throttling, load, connection saturation, and host/pod distribution. If metrics are unavailable, state that saturation is unverified and use deployment replicas/resources only as capacity context.
9. Attribute code only when a matching exception stack, source file/line, or verified repository checkout at the deployed commit connects the code to the failure. A handler span identifies an inspection point, not a causal line.
10. Report confirmed evidence, strongest hypothesis, ruled-out explanations, and unresolved requirements in separate sections. Never turn a successful downstream HTTP response into proof that it met the caller’s latency budget, and never turn latency correlation into proof of the triggering exception.

## Release correlation and observability-deployment checks

When an error-rate alert starts after an application release, a tracing rollout, or both:

1. Build a UTC timeline from the alert onset, the exact deployed image/version/commit per service, and relevant application and platform/Helm changes. Distinguish a merged production branch from a verified completed deployment.
2. Compare the deployed artifact with the prior production artifact—not just the current working tree. Inspect runtime/Python, lockfile-resolved dependencies, entrypoint/worker configuration, and request-path code changes. Treat unpinned prior dependencies as unknown unless the old image manifest or SBOM proves their versions.
3. Inspect the service's effective observability configuration and its history independently from application code: tracing enabled state, admission/injected library version, sampling, debug logging, profiling, and instrumentation mode. A current template or repository default is not proof that the deployed workload received it; verify rendered/runtime values where possible.
4. Separate application failures from observability changes. Compare edge/ingress HTTP status counts with APM request/error spans, trace coverage, service/version tags, and sampling. A new instrumentation rollout can expose previously unobserved exceptions or change denominators; it does not by itself prove that it caused application 5xxs. High sampling/debug/profiling may be a performance hypothesis, not a causal finding without resource and latency evidence.
5. Rank code/config hypotheses by changes shared across affected services and changes unique to each service. A concrete changed request-path client or dependency is a testable lead, not a root cause until a matching error stack, trace, or runtime failure establishes the connection.
6. If observability or workload access is unavailable, continue only with verifiable commit/config/dependency evidence, label runtime deployment and telemetry as unverified, and explicitly request the monitor URL/time window plus a representative trace or stack. Do not turn the access gap into a confident cause or imply that a source review substitutes for production evidence.

## Source and configuration inspection pattern

For an HTTP client call, capture:

- URL construction and endpoint/resource;
- client library and call site;
- timeout/deadline symbol and default;
- environment-variable or config override;
- exception types caught or re-raised;
- caller code that maps the exception to HTTP status;
- later pipeline stages that can also fail.

Then verify the deployed revision with `git show <deployed-ref>:<path>` and search deployment templates for the configuration symbol. A source default is not the effective production value until runtime environment/configuration is checked.

## Evidence language

Use precise labels:

- Confirmed: directly present in source, config, trace, aggregate, or log output.
- Strongly correlated: repeated across distributions/traces but not causally linked by an exception or change record.
- Possible: technically consistent but missing direct evidence.
- Unknown: required telemetry/configuration was not available.

Prefer: “latency was a contributing condition; the exact 500-triggering exception is unconfirmed” over “the dependency timeout caused the incident” when the trace does not establish the latter.

## Verification checklist

- [ ] Canonical service and endpoint identities resolved.
- [ ] Incident counts and latency distribution quantified.
- [ ] End-to-end and slow-dependency traces linked.
- [ ] Downstream status separated from downstream duration.
- [ ] Actual client timeout source inspected.
- [ ] Runtime override searched and, if possible, read from the deployed workload.
- [ ] Probe/deployment timeouts not misclassified as request timeouts.
- [ ] Broad exception/error mapping inspected.
- [ ] Resource saturation measured or explicitly marked unverified.
- [ ] Code-level claim tied to a matching stack/source line, or explicitly withheld.

## Supporting references

- `references/timeout-latency-evidence.md`: timeout-versus-latency investigation matrix and reporting template.
- `references/datadog-apm-flow-measurement.md`: exact-flow request counts, trace coverage, CPU/memory aggregation, and compact Datadog SDK queries.
