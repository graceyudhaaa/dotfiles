---
name: observability-release-readiness
description: "Use for telemetry-backed production release decisions."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [DevOps, Observability, Datadog, Release, Production, APM]
    category: devops
    related_skills: [sdlc-review, sagemaker-pipeline-migration, grounded-citations]
---

# Observability Release Readiness

## When to Use

Use this skill when a user asks whether a staging version, migration, or service
change is safe to promote to production based on telemetry. The output is a
bounded release recommendation, not an assumption that a successful query means
successful behavior.

## Core rule

Never recommend production promotion from an unverified or empty telemetry
result. An empty Datadog query is an observability/data-identification failure,
not evidence that the service is healthy. Report the decision as blocked or
inconclusive until the correct trace/service/environment/version is identified.

## Procedure

1. Establish the identity of the candidate.
   - Capture the exact service name, environment tag, version/deployment tag,
     commit or image identifier, migration window, and—if available—the trace
     URL or trace ID.
   - Do not infer tag values from the product name. Confirm whether the
     environment is `stg`, `staging`, `prod`, `production`, or another value.

2. Query narrowly first.
   - Search APM spans for the exact service and environment over the migration
     window.
   - For Kubernetes deployments, confirm the candidate from live span tags such as
     `kube_deployment`, `kube_namespace`, `pod_phase`, `image_tag`, and `version`,
     not only from the CI job URL. In this environment, production may emit
     `env:prd` rather than `env:prod`; use the discovered tag exactly.
   - Treat one HTTP 200 from the new version as initial rollout evidence only.
     Compare request volume by old and new `version`, status code, and resource;
     retain a canary/preliminary decision until the new version has sufficient
     representative traffic and the old version has drained.

3. If the result is empty, diagnose identity before judging health.
   - Broaden the time range.
   - Search the service/product name without the environment filter.
   - Search logs for the name and inspect service/environment/version fields.
   - Use raw logs with extra fields to discover the actual `service`, `env`,
     `version`, host, and Kubernetes identity fields; a product-name search may
     return telemetry from a different environment than the one requested.
   - Check deployment/change stories separately, but treat an empty change-story
     result as inconclusive because deployment integrations may not emit stories.
   - Try likely alternate service/environment tags only when supported by
     discovered telemetry or user-provided context.
   - If all searches remain empty, stop and request the trace URL/ID or exact
     Datadog identifiers. Do not claim the service is healthy or unhealthy.

4. Evaluate the candidate against release gates.
   - Error and failure spans: presence, rate, and whether failures are expected.
   - HTTP/RPC status codes and exception/error messages.
   - Latency and timeout behavior against the agreed baseline or SLO.
   - Downstream dependencies, retries, throttling, and partial failures.
   - Version consistency: confirm the inspected spans actually belong to the
     candidate being promoted, rather than another deployment.
   - Migration-specific correctness: compare old/new paths, payload/schema
     compatibility, data writes, idempotency, and rollback signals where
     observable.

5. Validate route and contract equivalence before deciding.
   - When staging and production expose different URL forms, inspect the checked-out
     repository's URL declarations and view dispatch, including category/path
     kwargs and default configuration. Same view class does not automatically
     mean same runtime behavior.
   - Run existing focused route tests, but label mocked executor tests as routing/
     view evidence only; they are not model, downstream, latency, or payload-contract
     validation.
   - If credentials are needed, resolve the actual `pass` entry names with `pass ls`
     and read values without printing them. User-provided filenames (for example
     `.gpg` paths) may not be valid `pass show` paths.
   - Exercise both route forms against the real staging base URL with a known-valid
     current payload. Record HTTP status, response shape, and timing without
     logging credentials or sensitive payloads.
   - If the request is rejected by validation, treat that as contract evidence only:
     compare whether both routes produce the same validation behavior, then obtain
     a payload from a successful current trace/client before claiming model parity.
   - Separate network/setup failures (DNS, connectivity, auth) from application
     responses; neither proves endpoint health or equivalence.

6. Stress-test only with explicit scope and safe defaults.
   - Treat load generation against staging as a side effect: obtain the user's
     concurrency and duration approval before starting it.
   - Prefer a light baseline first (for example, 2 workers for 1 minute per
     route), then report request count, HTTP-success count, transport/non-2xx
     errors, and latency min/average/p50/p95/max separately for each route.
   - Use the same authenticated, representative payload for route comparisons;
     do not log client credentials, secrets, or full sensitive payloads.
   - Distinguish HTTP/latency stability from model correctness: HTTP 200 with
     an empty result such as `[]` proves availability and contract acceptance,
     not successful prediction quality.
   - Keep stress evidence bounded: a light test does not establish production
     capacity and must not erase contradictory APM tail-latency evidence.

7. State the decision with evidence boundaries.
   - Recommend promotion only when the candidate is identified and the observed
     gates are acceptable, while naming remaining risks and rollout safeguards.
   - Recommend staged/canary promotion when evidence is positive but limited.
   - Mark the decision inconclusive/blocked when telemetry is absent,
     mismatched, or insufficient. Say exactly what evidence is missing.
   - Never convert a lack of matching traces into a clean bill of health.

8. Provide actionable next inputs.
   - Ask for the minimum missing identifier: Datadog trace URL/ID, exact service
     and env tags, deployment/version tag, or migration time range.
   - Link the relevant Datadog explorer/trace URL when the tool provides one.
   - Keep the response concise but include the query scope, result, decision,
     and blocker or release conditions.

## Evidence format

Use a compact structure:

- Candidate: exact version/image/commit and environment
- Telemetry scope: query and time range
- Findings: errors, latency, dependencies, and version match
- Decision: promote / canary / hold / inconclusive
- Conditions: explicit remaining gates and rollback/monitoring steps

For high-stakes decisions, cite or link the actual trace/query results. Do not
invent metrics, trace IDs, version identifiers, or healthy status.

## Pitfalls

- Treating zero returned spans as zero errors.
- Searching only a guessed `service` and `env` pair, then concluding no data
  exists without broader discovery.
- Reviewing a trace without verifying its deployment/version identity.
- Approving production based on one successful request when migration behavior
  needs multiple representative paths.
- Confusing a Datadog explorer URL for proof that matching telemetry exists;
  inspect the returned count and spans first.
- Asking for broad context when a trace URL/ID or exact tags would resolve the
  blocker directly.

## References

- Session-specific Datadog discovery notes: `references/datadog-empty-result-triage.md`
