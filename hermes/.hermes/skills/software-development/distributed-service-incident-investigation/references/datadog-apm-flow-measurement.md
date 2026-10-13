# Datadog APM flow volume and resource measurement

Use this procedure when a request names a multi-service path and asks for request volume, one-request latency, and per-service resource use.

## Establish the flow

1. Resolve exact Datadog service names, environment tags, and endpoint/resource names. Service-catalog dependency edges suggest where to look; they do not prove that one request traversed every edge.
2. Find a representative trace in the requested environment. Record its trace ID, UTC timestamp, root resource, root duration, and each relevant service-entry span's resource, duration, and status.
3. Verify every named hop appears in the same trace. If a hop is absent, report a partial trace and search for another request. Do not describe a partial trace as end-to-end evidence for the full path.
4. Report one-request latency from that trace's root-span duration. Keep it distinct from service-level average or percentile latency.

## Count requests over a historical window

- Prefer APM resource statistics or APM hit metrics for request volume. For `queryScalarData`, the APM resource-stat query uses `dataSource: "apm_resource_stats"`, `stat: "hits"`, and exact `service`, `env`, and (when the question is route-specific) `resourceName` filters.
- Example Datadog metric query when the service emits servlet hit metrics: `sum:trace.servlet.request.hits{service:rocket,resource_name:post_/rocket/v3/valuate/predict} by {env}.as_count()`. Validate metric and tag names with metric context first. This counts entry-route hits; it does not prove every hit completed every downstream hop.
- Use the exact requested start and end timestamps. `queryScalarData` requires Unix epoch milliseconds; use `Date.parse` on explicit RFC3339 timestamps.
- Verify that returned data covers the entire interval before reporting a one-year total. State the actual start/end coverage and any retention gap.
- `aggregate_spans` counts retained spans. Span retention, sampling, and indexing can make that count differ from actual request hits. Do not use retained span counts as an unqualified request total.
- Do not sum request counts from several services to report one flow count. Count the entry route for initiated flows; use same-trace evidence or a clearly defined dependency-specific query to establish downstream traversal.

## Measure CPU and memory per service

1. Discover metric names, units, and tag keys from metric context. Filter by exact environment and service or workload tags; do not assume APM `service` and container tags map identically.
2. Choose spatial (cross-series) and temporal aggregation separately. `avg` across series reports mean per-series use, not fleet total; `sum` across series reports total fleet use at each time point. `max` across series and time reports the hottest-series peak, not fleet peak. For fleet peak, sum across series first, then take the temporal maximum. Label whether CPU is cores, nanocores, or a percentage, and whether memory is bytes, MiB, or another unit.
3. Record the measurement interval, aggregation, unit conversion, and data coverage. Missing series mean unknown or unavailable, not zero.
4. Separate observed resource use from configured requests/limits. Do not infer saturation from utilization alone.

## Compact multi-query execution

For multi-query Datadog investigations, call `mcp__datadog__search_datadog_sdk` first. Select the exact SDK operation and expand its referenced request/response types before building the request. Run independent queries through `mcp__datadog__execute_code`, then reduce results inside the sandbox to the requested totals, grouped values, coverage bounds, and units. Avoid returning full span or metric payloads when a concise summary is sufficient.

For scalar metric responses, read `result.data.attributes.columns`; each column's parallel `values` array corresponds to its result rows. Use the discovered type definitions rather than guessing field names or enum values.

## Reporting checklist

- [ ] Exact service/resource identities and environment stated.
- [ ] One trace ID, timestamp, root latency, and observed per-hop status/duration recorded.
- [ ] Full path verified in that trace, or partial coverage stated plainly.
- [ ] Flow count source is a hit/request statistic, not an unqualified retained-span count.
- [ ] Full-year coverage verified, or shorter retention window and limitation stated.
- [ ] CPU and memory aggregated per service with units and measurement interval.
- [ ] Unknown, unsampled, or missing telemetry is not reported as zero.
