# Kubernetes Readiness Correlation for Dependency Failures

Use this reference when an APM dependency failure is a refused TCP connection to a Kubernetes Service.

## Verified Datadog pattern

1. Discover metric metadata and dimensions before querying. For Kubernetes State Core, the readiness metric is `kubernetes_state.pod.ready`; useful dimensions include `kube_namespace`, `kube_deployment`, `kube_replica_set`, `pod_name`, and `condition`.
2. Scope to the exact namespace and deployment. Count only `condition:true`:

```text
sum:kubernetes_state.pod.ready{<namespace-tag>,<deployment-tag>,condition:true}
```

3. Query per `pod_name` when identifying which pods changed state:

```text
max:kubernetes_state.pod.ready{<namespace-tag>,<deployment-tag>} by {pod_name,condition}
```

4. Align the query window and interval with the exact failure timestamp. A 30-second gauge rollup may interpolate between samples and return fractional values such as `4.5` or `5.5`. Report those as a transition/range, not an exact integer count.

## Evidence boundaries

- `pod_phase:running` is not equivalent to Ready.
- A nonzero ready-pod count rules out an all-pods-unready outage, but does not rule out a subset outage, stale Service endpoints, endpoint propagation delay, or an application process not listening on the target port.
- Later successful APM requests prove recovery/availability at those later timestamps, not readiness at the original failure instant.
- If per-pod results are truncated, record that limitation and do not claim a complete pod inventory.
- Correlate readiness with Service endpoint membership, restart/crashloop events, readiness/liveness failures, deployment changes, and listener state before assigning readiness as the sole root cause.

## Reporting template

- Failure timestamp: exact UTC timestamp and trace ID/link
- Readiness query: exact metric, tags, condition, interval, and window
- Count: integer value or explicitly labeled transition/range
- Per-pod state: ready/not-ready/unknown, only when fully returned
- Conclusion: all pods unready / reduced readiness / readiness not implicated / inconclusive
- Remaining checks: endpoints, restarts, probe failures, rollout, and port listener
