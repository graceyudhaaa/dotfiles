# Cross-repository Polaris contract recipe

Use this recipe when a producer repository and a shared HTTP/event client must be upgraded together.

## 1. Treat the authoritative catalog as executable contract data

If the repository contains a segment directory, schema CSV, or generated contract catalog, inspect it before naming keys in code. Human-readable labels are not sufficient: reconcile emitted keys and supported category combinations against the catalog.

For segment-style payloads:

- Build a focused fixture containing behavior rows, history rows, positive flags, and zero-activity rows.
- Join sources on the actual producer identity field, such as `user_id_category`, not a guessed separate ID/category pair.
- Assert every emitted key is present in the authoritative catalog.
- If the catalog has per-offering no-purchase keys, emit those keys rather than inventing a generic `HAVENT_PURCHASE` key.
- Skip category/key combinations absent from the catalog; do not emit all Cartesian combinations merely because the source columns exist.
- Keep positive-only catalog entries positive-only when no corresponding zero-state entry exists.

## 2. Make the shared client validate the new envelope

Keep payload construction pure in the producer repository. Add a shared DTO for the exact root envelope, for example:

```python
class PolarisBatchPayload(BaseModel):
    sync_id: UUID4
    data: list[PolarisUserSegmentMutation]
```

Expose a dedicated shared-client method such as `publish_batch()` that validates/serializes the DTO, while preserving the generic `publish()` method for existing callers. Retry only transient server responses, with a bounded five-attempt exponential policy; do not retry validation, authorization, not-found, or rate-limit errors unless the external contract explicitly requires it.

## 3. Keep lightweight imports lightweight

A shared package's `__init__.py` should not eagerly import every data-system integration merely because a lightweight client needs one helper. If importing the Polaris client pulls in unrelated Athena, Redshift, Sheets, or dataframe dependencies, use lazy exports (`__getattr__`/`import_module`) or move the dependency import behind the narrow call site. Verify the client can be imported in an isolated environment containing only its own runtime dependencies.

## 4. Test the production seam without network access

Use real payload construction and DTO validation, but fake the HTTP session at the shared-client boundary. Cover:

- exact `{sync_id, data}` keys;
- UUID validation;
- mutation field shape and non-negative user IDs;
- partition header forwarding;
- 5xx retry count and delays;
- no retry for client-side failures;
- behavior/history merge and removal calculation;
- zero-activity/no-purchase output;
- catalog membership of emitted keys.

Run the focused test first and observe the expected RED failure for each new contract clause, then run the repository suite after GREEN.

## 5. Verify across repository boundaries

When the producer imports a shared library from a sibling checkout, run a dry-run with both source roots on `PYTHONPATH` and validate a real sample-data batch without calling the network. If the normal `uv run --with ... ty` wrapper cannot expose installed packages to Ty, use a disposable virtualenv under `/tmp`, install the relevant dependencies there, and run Ty against both source trees. This is a repeatable quality-check workaround, not evidence of deployment readiness.

Check ignored-file rules when adding CSV/fixture files. A fixture that exists locally but remains ignored will not be reviewable or reproducible; add a narrow negation for the intended fixture paths rather than broadly unignoring the entire data tree.

## 6. Separate local confidence from deployment readiness

If the pipeline supports an optional history input but the current orchestration does not produce or mount it, document that limitation explicitly. Do not claim combined production behavior or staging readiness from a local dry-run. Keep AWS/staging execution behind explicit readiness confirmation, and record whether verification was canonical tests, ad-hoc smoke, compile/type checks, or live execution.
