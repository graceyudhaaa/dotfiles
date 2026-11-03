# HTTP 5xx observability hardening reference

Use this when a critical HTTP endpoint returns a generic 5xx and the existing logs suppress the root exception.

## Evidence sequence

1. Correlate the exact request with both the Datadog decimal trace ID (when present) and the W3C trace/span identifiers.
2. Inspect the trace tree and timings before changing timeouts. A fast image-index 200 does not prove the complete pipeline succeeded; absence of an Elasticsearch span is also evidence about that request.
3. Identify the first application boundary after the successful downstream call. Treat the exact exception as unknown until traceback or source evidence confirms it.
4. Add deterministic local tests before implementation:
   - generic `/predict` exception produces HTTP 500, `logger.exception`, traceback text, and safe scalar fields;
   - completion log includes status/outcome/duration and excludes payload data;
   - fake image-index span records resource, item counts, HTTP status, timeout/error type, and non-2xx outcome;
   - active predict span receives error outcome/type tags.
5. Run focused RED→GREEN cycles, then the full offline suite and compile checks.

## Safe logging contract

Allowed fields: endpoint/path, site code, bounded numeric IDs where policy permits, item counts, status codes, outcome, duration, downstream service name, pipeline step, and trace/span identifiers. Avoid request bodies, response bodies, image URLs, customer text, auth headers, tokens, and complete object/list representations. Replace payload `print` calls with structured logger calls.

## Datadog contract

Keep `ddtrace-run` as the process entrypoint when it already provides Flask, requests, and boto3 instrumentation. Add custom spans only for business boundaries and tags that auto-instrumentation cannot provide. Make imports optional or provide a no-op tracer seam so unit tests do not require a Datadog agent. Set error/status tags before the endpoint returns its generic 5xx, while keeping exception details out of the public response body.

## Local isolation

Set test-only environment defaults before application imports. Disable cloud metadata lookup, use loopback downstream URLs and placeholder tokens, and keep the default pytest target restricted to offline tests when integration tests require live services. Verify absence of outbound calls with monkeypatched clients and fake tracers.

## Handoff boundary

Verify the branch, commit list, full test output, compile result, Docker entrypoint, and clean worktree. Do not push, create an MR, deploy, or run STG/production traffic unless separately authorized. Record resolver/private-dependency installation caveats as caveats, not as successful setup claims.
