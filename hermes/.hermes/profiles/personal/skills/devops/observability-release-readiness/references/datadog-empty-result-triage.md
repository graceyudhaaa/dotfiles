# Datadog Empty-Result Triage

## Lesson

A Datadog query for `service:ml-pricing env:stg` returned zero APM spans over
seven days. Broader searches for `ml-pricing` in APM and logs over 30 days, and
`pricing` in APM over 90 days, also returned zero results. The correct
conclusion was not that the service was healthy; the candidate could not be
validated because the service/environment identifiers or telemetry availability
were unresolved.

## Reusable response

1. State the exact query and time range.
2. State the returned count honestly.
3. Explain that zero matches do not establish zero errors or successful health.
4. Broaden discovery only enough to identify alternate service/env/version tags.
5. Request a Datadog trace URL/ID or exact tags if discovery remains empty.
6. Keep production promotion blocked or inconclusive until the candidate trace
   is identified and its version, errors, latency, and dependencies are checked.

## Tool-specific notes

The Datadog span search result can provide a traces explorer URL and base URL,
but the explorer link itself is not evidence of matching telemetry. Inspect the
returned count and span payload before citing the query as a finding.
