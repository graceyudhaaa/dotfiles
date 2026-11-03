---
name: observability-error-investigation
description: "Use when tracebacks are missing. Verify capture end to end."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [observability, tracing, error-tracking, datadog, tracebacks, debugging]
    related_skills: [systematic-debugging, test-driven-development, distributed-runtime-root-cause]
---

# Observability Error Investigation

## Purpose

Use this skill when an application returns an error but the traceback is missing, incomplete, or cannot be correlated with the distributed trace. Treat application logs, trace-span error metadata, and backend delivery as separate contracts. A log line that says an error occurred does not prove that the tracing backend stored the traceback.

## Core workflow

1. Establish a safe, deterministic reproduction or a representative trace. Preserve exact trace IDs and timestamps without exposing credentials or customer payloads.
2. Trace the exception path in source. Identify where exceptions are caught, whether they are re-raised, and whether the active request span still exists at the catch site.
3. Inspect logging configuration and the runtime launcher. Confirm that exception logging uses `logger.exception(...)` or `exc_info=True`, and identify whether logs are collected from stdout, stderr, or a file handler.
4. Inspect tracing bootstrap. Verify `ddtrace-run` or equivalent instrumentation, the active tracer/span, and deployment-provided service/environment/version settings. Do not mistake an installed package for a functioning deployed tracer.
5. Add a regression test before the fix. Test the logging and tracing persistence paths independently.
6. In the active `except` block, preserve the Python traceback in application logs and attach the original exception to the active Datadog span with the supported API:

   ```python
   span.set_exc_info(type(error), error, error.__traceback__)
   ```

   Safe bounded tags such as `error.type`, `error.msg`, and `error.stack` may supplement this when needed. Never log request bodies, credentials, authentication headers, image URLs, customer data, or downstream response payloads.
7. Verify with the focused regression test, the full suite, compilation, lint/diff checks, and—only with explicit readiness—one safe STG end-to-end failure. Read the resulting trace and logs back before claiming backend storage.

## Datadog MCP-to-source workflow

When Datadog MCP is expected, verify the configured server and authentication before claiming access is missing. Then correlate bounded log/span evidence to the deployed source version and, where appropriate, add a narrow test-first fix. Follow `references/datadog-mcp-trace-to-source.md` for the MCP checks, span-count cautions, deployed-commit mapping, tenant-safe database-write fix pattern, and dirty-checkout hotfix workflow.

## TDD regression pattern

Use a fake tracer and fake span whose `set_exc_info` records `(exception_type, exception_value, traceback)`. Inject a safe synthetic exception into the endpoint. The test must initially fail because the span has no exception context. After implementation, assert:

- the endpoint returns the expected error status;
- the captured log contains the exception message and `Traceback`;
- the span received the original exception type and value;
- the span received a non-null traceback;
- sensitive fixture fields are absent from logs.

The test must not rely solely on `LOGGER.exception(...)`: that proves log emission, not Datadog error-event storage.

## Error-branch coverage

Apply the persistence helper to every relevant error branch, including typed downstream exceptions and generic exceptions. Keep the helper inside the active exception context so `error.__traceback__` is available. If no active span exists, do not fail the request merely because tracing is unavailable; the application logger must still preserve the traceback.

## Verification boundaries

Unit tests prove that application code calls the tracing API. They do not prove Datadog backend delivery. For deployment verification, confirm the running image uses Datadog instrumentation, tracing is enabled, the Agent endpoint is reachable, and logs are collected. Generate one deliberately safe test error, correlate it using the trace ID, then disable or remove the trigger.

## Safety and reporting

Separate proven facts from hypotheses. Report exact source locations, test output, and deployment verification status. Do not claim the original production root cause from timing or a partial trace alone. If local tracing is disabled or unavailable, say so explicitly rather than treating a no-op tracer test as end-to-end validation.

See `references/observability-error-investigation.md` for the compact checklist and reusable implementation shape.
