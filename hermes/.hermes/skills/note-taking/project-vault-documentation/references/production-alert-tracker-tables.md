# Production Alert Tracker Tables

Use this reference when adding Datadog or other production monitoring incidents to an existing Obsidian tracker table.

## Procedure

1. Read the tracker before editing. Preserve the existing headers, table schema, and row structure.
2. Add one row per distinct monitor alert or incident unless the user explicitly asks for one row per event, trace, or individual error.
3. Interpret `Number of Alerts` as the count of distinct alerts represented, not the number of failed requests. If the request is ambiguous, state that interpretation in the RCA.
4. Preserve the exact alert date, application/environment, and monitor name.
5. Include every user-provided evidence URL exactly as supplied. Direct links to event explorers and traces belong in the RCA or a dedicated evidence column; do not replace long canonical URLs with guessed or normalized identifiers.
6. Keep confirmed evidence separate from unresolved mechanism. For Datadog/Kubernetes incidents, retain the causal chain: observed application error → dependency/service failure → deployment/readiness/endpoint evidence → recovery time.
7. Do not claim a code release, exact manifest change, or readiness-probe failure unless the evidence proves it.
8. Read the exact tracker back after editing. Verify the requested headers, row count, evidence URLs, and Markdown table integrity.

## Datadog/Kubernetes RCA shape

Use concise wording that identifies:

- the gateway/service and HTTP error;
- the backend dependency and refused/unavailable connection;
- ready/available replica and Service endpoint evidence;
- Kubernetes condition and recovery timestamps;
- what remains unknown, such as the exact manifest field or probe failure.

Avoid turning a monitor's alert count into a request/error count, and avoid presenting an earlier hypothesis as the final RCA after stronger event evidence is available.
