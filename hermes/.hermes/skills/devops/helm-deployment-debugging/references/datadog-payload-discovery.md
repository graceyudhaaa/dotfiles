# Datadog payload discovery for safe deployment tests

## Purpose

Find evidence that an endpoint is exercised successfully without extracting customer request bodies or replayable production payloads.

## Evidence pattern

1. Identify exact APM service names through the service catalog/entity search.
2. Search spans by service and environment, then narrow to the endpoint only after observing the actual resource name. For Umbrella, the observed resource was `POST /predict` and the application operation was `umbrella.api.views.predict`.
3. Inspect only safe metadata:
   - environment
   - cluster/namespace/deployment and ReplicaSet
   - image tag/digest
   - pod phase
   - HTTP status
   - duration
   - route/resource name
4. Search for successful spans (`status:ok` or HTTP 200) and error spans separately. A successful `/metrics` probe is not successful application traffic.
5. Search the repository for maintained integration fixtures and cite their file/function path. Return a redacted payload schema rather than raw ad identifiers, titles, descriptions, or image URLs.

## Reporting rules

- “Confirmed working payload” requires an actual approved fixture or a successful test request whose safe fixture identity is known.
- If APM shows successful endpoint traffic but not request contents, report “successful traffic observed; payload unavailable.”
- If staging has no endpoint traffic, report “no confirmed staging payload,” even if deployment and health probes are good.
- Production payload replay is not an acceptable stress-test default. Use a dedicated staging fixture with synthetic or explicitly approved data.
- Do not include credentials, authentication headers, full request bodies, image URLs, customer data, or downstream response bodies in notes or replies.

## Reusable query shape

Use the Datadog APM span search with the exact service/environment and a bounded time window. First discover resources with `service:<name> env:<env>`, then narrow to `POST /predict` or the observed endpoint and inspect HTTP status. If the query returns no results, broaden the resource filter before concluding that traffic is absent.

## Umbrella session evidence example

- STG had healthy `/metrics` spans and a running deployment, but no `/predict` spans in the searched window.
- PRD had successful `POST /predict` spans, but Datadog did not expose request bodies or the new safe `predict.*` metadata for those deployed revisions.
- The repository fixture candidate was `integration/integration_test.py::test_za`; it was not treated as a confirmed STG fixture because it uses old external test data and belongs to a different site code.
