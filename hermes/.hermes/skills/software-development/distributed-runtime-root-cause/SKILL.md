---
name: distributed-runtime-root-cause
description: "Use when investigating distributed service failures."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [distributed-systems, observability, root-cause, datadog, timeouts, source-mapping]
    related_skills: [systematic-debugging, project-reconnaissance]
---

# Distributed Runtime Root Cause

Investigate production failures that cross service boundaries, such as API → upstream service → database. Produce an evidence-backed RCA that separates the observed symptom, contributing latency, immediate failure mechanism, and unresolved gaps.

## Core rules

- Follow the exact request from the application log into its distributed trace; do not substitute a representative trace from another request.
- A downstream HTTP 200 or `status:ok` does not prove that the caller met its latency budget, but it also does not prove that the caller timed out.
- Establish every timeout layer from source, startup command, deployment configuration, and runtime environment before attributing a failure to timeout.
- Compare the request duration with the configured thresholds. If the request fails well below all known timeout values, reject timeout as the immediate cause and inspect parsing, validation, and later pipeline stages.
- Keep confirmed evidence, likely contributing conditions, and unproven hypotheses in separate sections.
- Do not claim a source line as causal without an exception stack, source-mapped trace, or a reproducible source-level path.
- Redact credentials, tokens, request secrets, and unnecessary personal data from reports and durable notes.

## Workflow

1. Establish scope: service, environment, UTC window, endpoint, deployed version, and exact error count/rate.
2. Extract correlation identifiers from the application log: trace ID, parent/span ID, timestamp, host/pod, and request duration. Preserve identifiers literally.
3. Retrieve the exact distributed trace and enumerate the request chain. Record each service/resource, status, duration, error attributes, and whether the span is client-side or server-side.
4. Inspect aggregate telemetry to establish whether the symptom is distributed: request volume, p95/average latency, error rate, version and host distribution, and dependency latency across multiple hosts.
5. Map the trace to source. Read the route, pipeline/orchestration, external-client call, response parser, and exception handlers at the deployed commit.
6. Build a timeout hierarchy:
   - downstream client timeout (`requests`, HTTPX, SDK, etc.);
   - application server/worker timeout (Gunicorn, uWSGI, ASGI server);
   - ingress, proxy, service mesh, or load-balancer timeout;
   - Kubernetes liveness/readiness probe timeout, explicitly excluded from request handling analysis.
7. Compare observed duration with each threshold. A server-side dependency span may complete with 200 after the caller has failed, but a request that returns 500 in 2 seconds cannot be attributed to a 30- or 40-second timeout without another configured layer.
8. Inspect broad exception handlers. If they return HTTP 500 without logging the exception and traceback, record that as an observability gap and avoid inventing the hidden exception. Inspect preceding pipeline-stage logs and all unchecked response fields/JSON parsing operations.
9. Verify the final hypothesis against the exact trace and code path. State what is ruled out, what is supported, and what evidence is still required.
10. If documenting the incident, include direct telemetry links, exact source paths/lines, the timeout hierarchy, and a concise follow-up to capture the missing exception or runtime configuration.

## Distributed trace interpretation

Use the caller span and dependency span together:

- Caller HTTP 500 + dependency HTTP 200 + dependency duration below caller timeout: likely caller-side parsing, validation, later pipeline, or another downstream failure; timeout is not proven.
- Caller duration near a configured deadline + dependency completes later or has a client-side timeout/error: timeout is plausible, but verify the exception or proxy event.
- Dependency HTTP 200 with high latency across many hosts: a latency contribution is supported, not necessarily resource saturation or the immediate 500 cause.
- Missing child spans: do not assume the call did not occur; check instrumentation, sampling, trace propagation, and the exact trace retrieval view.

## Source-code checkpoints

For Python Flask/Gunicorn services, inspect:

- route handler and its broad `except Exception` block;
- HTTP client construction and scalar versus connect/read timeout semantics;
- `response.json()` and required-key accesses;
- pipeline ordering after the upstream call;
- Gunicorn command line and any `--timeout`/configuration file;
- deployment environment variables that can override source defaults.

A broad handler that prints a request identifier and returns 500 without `logger.exception(..., exc_info=True)` proves only that an exception occurred. It does not identify whether the exception came from an upstream timeout, malformed JSON, a missing response field, a database mapping, or later business logic.

## Deployment-source boundary and restart diagnosis

When a runtime URL or setting is absent from the application repository, do not conclude that it is generated or mysterious. Trace configuration across repository boundaries: application code → environment-variable loader → image/startup command → Helm/Kustomize/Terraform values → rendered workload. Search sibling deployment repositories and release wiring, not only the service checkout. Preserve the exact rendered value and identify whether it was baked into the image or injected at pod startup; module-level configuration is usually read once during import, so an environment correction requires a rollout.

Treat an application request exception and a pod restart as separate hypotheses. A Flask/Gunicorn route that catches `Exception` and returns HTTP 500 normally does not terminate the worker. Compare the traceback with container termination state, previous-container logs, Kubernetes events, and liveness/readiness probe configuration. A liveness probe on `/metrics` or `/status` is not evidence that `/predict` failures restarted the pod. Only attribute a restart to the request path when the container exit reason, worker crash, OOM, or failed probe establishes that causal link.

When a liveness endpoint fails after a dependency upgrade, inspect custom instrumentation that overrides private third-party APIs. Reproduce the endpoint with at least one labeled metric populated; an empty registry can hide a broken child-sample implementation. Compare the deployed dependency version and its expected internal tuple/schema with the application's override. For `prometheus-client`, a custom `_child_samples()` implementation returning legacy three-field tuples can fail under versions that unpack six fields, causing `/metrics` HTTP 500 and probe-driven restarts. Test `generate_latest()` in the production image, not only application startup or a registry with no populated children. Treat startup warnings (for example, gevent monkey-patching warnings) as separate evidence until they correlate with a worker exit.

For data-dependent pipeline failures, reproduce the exact malformed/edge input in a focused regression test before changing production code. Third-party similarity/tokenization libraries can raise arithmetic exceptions for empty feature vectors even when the input strings are non-empty (for example, strings shorter than the configured q-gram size). Add an explicit domain fallback with documented semantics—identical missing vectors should score as identical, while one-sided or incomparable vectors should use the maximum distance—and test the smallest reproducing inputs. Separate this local robustness fix from upstream data-integrity issues such as stale cross-service mappings or 404s.

See `references/runtime-config-and-data-edge-failures.md` for the repository-boundary and Kubernetes verification matrix.

## Celery worker lifecycle and side-effect boundaries

When diagnosing or changing Celery prefork tasks, map initialization and external side effects to the worker-process lifecycle before editing:

- Do not initialize Qt or other fork-sensitive process-local state in a task constructor or during parent-process task registration. Initialize it from a child-process hook such as `worker_process_init`, and verify that importing the worker leaves parent-process state uninitialized.
- Separate irreversible primary work (for example, rendering and publishing a media asset) from result notification. A notification HTTP error must not be caught as a primary-work failure and sent through the original job's DLQ/retry path, which can repeat the completed side effect.
- Put notification delivery in a separate task or durable outbox, route it to a queue the worker consumes, and retry only transient notification errors. Distinguish notification-task publish failure from downstream HTTP delivery failure; if publishing exhausts its own retries, log/alert without redriving completed primary work, and document the possibility of a lost notification if there is no durable outbox.
- Verify Celery task registration and routing by task name and configured queue. Decorated tasks may be `PromiseProxy` objects, so object identity against the app registry is not a reliable check.
- Regression tests should prove that notification retries do not rerun the primary side effect, that child initialization occurs through the worker-process hook, and that the notification route reaches a consumed queue. See `references/celery-prefork-and-side-effect-retries.md` for a focused procedure and Celery retry-test caveat.

## Verification checklist

- [ ] Exact log trace ID retrieved and matched to the request timestamp.
- [ ] All relevant child spans and statuses inspected.
- [ ] Dependency latency and caller latency compared.
- [ ] Timeout values traced through source, startup, deployment, and runtime override layers.
- [ ] Probe and deployment-operation timeouts excluded from request-timeout claims.
- [ ] Route/pipeline source lines read at the deployed version.
- [ ] Broad exception handlers and missing traceback logging identified.
- [ ] Confirmed evidence separated from likely cause and unresolved trigger.
- [ ] No secrets or unnecessary request PII copied into the report.

## Supporting references

- See `references/trace-to-code-timeout-correlation.md` for a compact reusable procedure and evidence template.
- See `references/django-connection-thread-affinity.md` when Django reports a `DatabaseWrapper` being used from a different thread; it covers execution-topology evidence, separating the initiating failure from retrying error handlers, and safe fix validation.
