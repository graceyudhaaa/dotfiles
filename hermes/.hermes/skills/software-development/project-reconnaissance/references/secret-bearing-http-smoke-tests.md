# Secret-bearing authenticated HTTP smoke tests

Use this preflight for an authenticated STG/production request when headers contain client IDs, client secrets, bearer tokens, cookies, or other credentials.

## Trace the credential path before sending

1. Inspect the exact live route, HTTP method, authentication classes, and likely side effects (database writes, audit logs, metrics, retries, downstream calls). A calculation/quote POST may still write logs or metrics.
2. Trace credentials across every hop: client → gateway authentication → header transformation/forwarding → backend handlers → success and exception logs → APM/telemetry. Read the gateway's redaction implementation and the backend's logging call sites separately.
3. Treat redaction at one hop as local only. Example observed in the AIP repositories: the gateway `api/base/logging_utils.py` redacts `x-client-secret` for gateway forwarding logs, but `api/base/network.py` forwards request headers (except `Content-Length` and `Host`), while backend `webquote/views.py` interpolates `request.headers` into success and error log messages. That source-level path means the gateway's redaction alone does not protect the backend log. Re-check the live deployed revision; local source is not proof of the running image.
4. If a secret may be written to downstream logs, do not send a credentialed request by default. Explain the exact risk and obtain informed user acceptance or wait until the downstream redaction is deployed and verified. A generic request to “test deployment” is not informed acceptance of known secret persistence.

## Resolve credentials without disclosure

- Interpret user-provided `${pass ENTRY}` notation as a password-store reference, not a shell expansion to copy verbatim.
- Check that each named `pass show ENTRY` succeeds and returns non-empty output without printing it.
- Keep secret values in process memory. Do not log them, write them to files, shell history, command-line arguments, or user-facing reports. Avoid shell tracing (`set -x`). If invoking curl, pass headers through a protected stdin/config channel where practical rather than embedding values in the command line.
- Never report secret values or lengths. Report only that resolution succeeded or which entry was unavailable.

## Probe and report safely

- Make a minimal unauthenticated health/version request first when available. This checks reachability, not authentication or business behavior.
- Verify the live route before relying on a local URL map. Suppress arbitrary response bodies: error pages can disclose configuration/routes, and business responses can contain user or pricing data. Report status, elapsed time, and only an explicitly safe/redacted response summary.
- Use explicit per-request timeouts and avoid client retries unless retry behavior is the subject of the test. Record UTC start/end for load probes and separate gateway response evidence from backend telemetry.
- Keep each claim scoped: health 200 proves that health route responded; authenticated quote 200 exercises more of the auth/forwarding/business path; neither alone proves deployment version, broad capacity, or production readiness.

## AIP example caveat

In the inspected local AIP gateway source, `api/base/views.py` logs redacted headers for gateway forwarding, but forwards the original headers through `api/base/network.py`. In the inspected webservice source, `webquote/views.py` logs full headers on both success and handled error paths. Treat this as a security gate for any request carrying `X-Client-Secret`; re-inspect the deployed implementation before testing because STG may run a different revision.