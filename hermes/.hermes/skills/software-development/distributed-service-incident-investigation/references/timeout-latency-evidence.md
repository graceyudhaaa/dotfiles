# Timeout-versus-latency evidence matrix

Use this matrix when a dependency returns HTTP 200 but the caller returns 5xx.

| Question | Evidence to inspect | Safe conclusion |
|---|---|---|
| Did the dependency fail at HTTP level? | Downstream status/error spans and logs | 5xx only when directly observed |
| Was the dependency slow? | Duration on representative spans plus p95/average/maximum | Latency degradation, not necessarily timeout |
| What timeout does the caller use? | Client call, imported config symbol, default, runtime env override | Effective value only after override check |
| Is the timeout total wall-clock time? | Client-library semantics and separate connect/read/deadline settings | Do not assume from a scalar value |
| Did the caller actually time out? | Caller exception, timeout attribute, deadline event, or matching log | Confirmed only with direct evidence |
| Why did caller return 500? | Exception boundary and response mapping | Identify exact class/path or keep unknown |
| Could a later stage fail? | Full pipeline after dependency call | Inspect parsing, mapping, later services, scoring |
| Is infrastructure saturated? | CPU, memory, throttling, load, connections by host/pod | Do not infer from latency or replica count |

## Common misclassifications

- Kubernetes readiness/liveness `timeoutSeconds` is a probe timeout, not an application HTTP-client timeout.
- Helmfile `timeout` is a deployment wait timeout, not a request deadline.
- A downstream HTTP 200 proves response status only; it does not prove the response arrived within the caller’s budget.
- A caller HTTP 500 before the configured client timeout disproves that specific client timeout as the sole explanation unless a runtime override or another intermediary deadline is proven.
- A broad `except Exception` can collapse request errors, JSON parsing errors, malformed response handling, later dependency failures, and scoring errors into one identical 500.
- A source default such as `int(os.getenv("SERVICE_TIMEOUT", "40"))` is not the effective production value when the pod environment is unknown.

## Minimum incident note wording

Confirmed:
- caller endpoint/status and error volume;
- downstream endpoint/status and duration;
- source call site and configured/default timeout;
- runtime override status;
- exception or absence of exception evidence.

Hypothesis:
- state the latency or dependency relationship and why it is plausible.

Unresolved:
- name the exact missing log, stack trace, deadline attribute, runtime environment value, or proxy configuration required to prove the trigger.
