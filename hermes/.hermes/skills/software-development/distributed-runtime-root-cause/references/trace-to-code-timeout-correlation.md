# Trace-to-code timeout correlation

Use this evidence table for a distributed HTTP failure:

| Layer | Evidence to capture | Interpretation |
|---|---|---|
| Application log | UTC timestamp, endpoint, status, elapsed time, trace ID | Anchors the exact request |
| Caller span | resource, duration, HTTP status, error fields | Shows where the caller failed |
| Upstream client span | peer service, duration, status, timeout/error fields | Shows the caller's view of the dependency |
| Upstream server span | route, duration, status, host/version | Shows whether the dependency completed |
| Database span | operation, duration, status, host | Identifies latency/error contribution |
| Source config | client timeout and environment default | Establishes caller deadline |
| Process startup | Gunicorn/uWSGI/ASGI timeout | Establishes outer worker deadline |
| Deployment/proxy | ingress/mesh/LB timeout | Establishes another possible deadline |

Procedure:

1. Convert the log's trace identifier to the exact Datadog trace ID format without normalizing or altering it.
2. Retrieve the exact trace, first as a service-entry summary and then by expanding the relevant caller span if child spans are collapsed.
3. Check whether the dependency returned 200 and how long it took. Do not use 200 as proof that the caller succeeded within its budget.
4. Compare the caller's elapsed time with every known timeout. If the caller returns 500 substantially before those limits, investigate code after the dependency call.
5. Read the route and pipeline source at the deployed commit. Identify response JSON parsing, required-key access, model/data conversion, and broad exception handlers.
6. Search logs for the handler's explicit error strings and for the framework-level exception handler. If the route catches `Exception` without a traceback, mark the exact trigger as unobservable from that log.
7. Report the strongest supported conclusion, not the most convenient hypothesis.

Example conclusion pattern:

"The exact trace shows caller HTTP 500 after 2.4 s, image-index HTTP 200 after 0.2 s, and no Elasticsearch child span. The configured image-index client timeout is 40 s and the Gunicorn default is 30 s, so neither timeout explains this request. The failure occurred after or around downstream candidate processing; the route's broad exception handler suppresses the traceback. A malformed/missing upstream response field or later pipeline exception remains to be confirmed from application logs."

Never copy raw request bodies, authorization headers, tokens, passwords, or personal data into the RCA note.
