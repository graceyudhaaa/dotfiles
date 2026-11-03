# Stateful Pipeline History Drift Checklist

Use when a production step reads a prior S3 snapshot, checkpoint, export, or event history to compute a delta.

## Evidence to collect

- Exact current and prior object keys and modification dates from the affected environment.
- Row counts and column names (or schema fingerprints) for both files.
- The same evidence for the corresponding STG/dev objects, without assuming that one environment's data can replace another's.
- The producer step, consumer step, and deployed pipeline/code version.
- Whether the prior object is absent, unreadable, malformed, or readable but schema-incompatible.

Inspect data safely: download only to a temporary location when needed, redact sensitive row values from logs, and remove temporary copies after analysis. Prefer schema/row-count inspection over dumping records.

## Recovery and code behavior

- Treat only explicit not-found codes as absence; let permission, network, decoding, and unrelated S3 errors surface.
- For missing required history, stop before external writes unless a separately approved bootstrap mode exists.
- For incompatible schemas, fail with the missing required field(s) and the expected recovery (restore/regenerate compatible history); do not invent composite IDs or drop removals unless semantics are proven.
- Do not automatically seed production from STG/dev or replay a production run to test a code change.
- Report code behavior and unresolved data repair as separate outcomes.

## Regression coverage

Write tests before production changes for: all configured fallback keys missing; non-not-found S3 errors propagating; valid history continuing through delta/offboarding logic; missing baseline refusing broad synchronization; and incompatible prior schema producing a clear diagnostic. If an API client can publish data, assert that unsafe/missing history fails before the client is invoked. Run the focused suite, relevant static checks, and syntax compilation before committing.