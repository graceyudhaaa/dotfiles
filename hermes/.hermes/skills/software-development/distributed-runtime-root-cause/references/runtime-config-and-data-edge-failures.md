# Runtime configuration and data-edge failure matrix

Use this compact sequence when a service reports an upstream 4xx/5xx plus a later application exception, especially when users report pod restarts.

## Configuration boundary

1. In the application checkout, find the URL construction and configuration loader. Record whether the value comes from an environment variable, config file, secret, or fallback.
2. Search the deployment/configuration checkout for the exact hostname and the environment-variable key.
3. Follow release wiring (Helmfile/chart values, overlays, or deployment templates) to the rendered workload.
4. Read the live pod environment and the rendered Deployment. Remember that module-level configuration is captured at import time; changing the value requires a rollout.

## Restart causality

Collect all four before claiming request-driven restarts:

- application traceback and HTTP status;
- `kubectl describe pod` container state and events;
- `kubectl logs --previous` for the terminated container/worker;
- liveness/readiness probe path, timeout, and failure threshold.

A caught route exception returning HTTP 500 is not equivalent to a worker crash. A probe on `/metrics` or `/status` can remain healthy while `/predict` fails. OOMKilled, signal exit, worker boot failure, and failed liveness probes have different remediation paths.

## Edge-input reproduction

Write a focused test using the smallest input that reproduces the third-party failure. Token/q-gram similarity implementations may divide by zero when one or both token vectors are empty, including short non-empty strings. Define and test the fallback explicitly:

- both missing/empty vectors: distance `0.0` when they represent the same absence;
- one-sided or incomparable vectors: maximum normalized distance `1.0`;
- ordinary inputs: preserve the library result.

Keep this robustness fix separate from an upstream 404 caused by stale mappings or a deleted record. The 404 may be safely skipped or classified as a downstream/data-integrity condition, but it should not obscure the local exception that actually aborts the pipeline.
