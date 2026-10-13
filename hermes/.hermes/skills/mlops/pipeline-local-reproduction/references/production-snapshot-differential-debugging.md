# Production snapshot differential debugging

Use this checklist for dated S3 inputs consumed by production pipelines when an adjacent environment succeeds or multiple downstream steps fail.

## Evidence collection

1. Record the exact run date/time, execution ID, step names, S3 URIs, and the runtime environment/config values that construct those URIs.
2. Confirm environment prefix mapping from the active config. Do not infer `stg`/`dev` from the display name alone.
3. For each exact current/prior/fallback object, use read-only metadata checks before downloading:

```bash
aws s3api head-object \
  --bucket "$BUCKET" \
  --key "$KEY" \
  --query '{LastModified:LastModified,ContentLength:ContentLength,ETag:ETag}' \
  --output json
```

A 404 means the expected key is absent; it does not prove the producer never ran or that another prefix is correct. Record that as missing state, distinct from authorization, network, and parsing errors.

4. Download only the exact files required for the repro into a temporary directory; never print user-level rows:

```bash
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
aws s3 cp "$CURRENT_URI" "$tmp_dir/current.csv" --only-show-errors
aws s3 cp "$PREVIOUS_URI" "$tmp_dir/previous.csv" --only-show-errors
```

5. Compare schema and cardinality without exposing records:

```bash
python3 -c 'import csv, pathlib, sys
for name in sys.argv[1:]:
    with pathlib.Path(name).open(newline="", encoding="utf-8") as stream:
        rows = csv.reader(stream)
        header = next(rows)
        count = sum(1 for _ in rows)
    print(pathlib.Path(name).name, "rows=", count, "columns=", len(header), "has_identity=", "user_id_category" in header, "header=", repr(header))' \
  "$tmp_dir/current.csv" "$tmp_dir/previous.csv"
```

For sensitive schemas, omit individual header names and report only required-column membership and schema version. Compare PRD and STG/dev snapshots for the same logical date, not merely similar-looking keys.

## Local reproduction

- Parse the downloaded files locally and call the same pure loader/selector that the pipeline uses.
- Assert the exact observed boundary: missing key returns the documented missing-state result; a legacy schema lacking a required identity raises the expected validation error before any publisher/checkpoint function is called.
- Keep the repro offline: inject readers/publishers or call pure functions. Do not run a script entrypoint that can publish, checkpoint, or upload.
- Preserve the original add/remove semantics in assertions. If the old snapshot lacks the identity needed to reconstruct removals, there is no reliable code-only coercion; locate a compatible historical source or pause for an owner decision.

## Interpretation and recovery gate

Classify each failure independently:

- Missing prior state: an expected S3 key returns not-found across configured fallback dates. This may select a full resend/bootstrap; quantify recipients/rows and require authorization before rerunning production.
- Incompatible prior state: the object exists but lacks the required identity/schema. Do not treat it as empty and do not silently emit add-only results when the contract requires removals.
- Other read failure: propagate it; never convert AccessDenied, timeout, malformed CSV, or arbitrary exceptions into a missing baseline.

Before a PRD retry, require an approved compatible prior snapshot at the exact configured key. Validate the staged artifact locally (header/schema, nonzero row count, identity parser, and expected output deltas) before any canonical S3 promotion. After an authorized run, read back the exact output/checkpoint keys and pipeline step status. Delete local downloaded production files when done.
