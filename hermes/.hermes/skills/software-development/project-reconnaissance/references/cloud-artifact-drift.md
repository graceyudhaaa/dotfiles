# Cloud pipeline artifact drift: production versus staging

Use this when a pipeline fails in production but succeeds in staging and consumes dated snapshots or persisted state from object storage.

## Evidence sequence

1. Resolve the actual environment mapping from code/config. Record exact production and staging bucket/prefix values; do not infer them from pipeline names alone.
2. Confirm the failing execution date, timezone, and exact current/previous keys built by the code. Use read-only object metadata calls for existence, last-modified time, size, and version/ETag where available.
3. Inspect downstream persisted baselines/checkpoints separately from upstream snapshots. Missing input and missing state are distinct fault classes.
4. Download only the exact objects needed to reproduce the failure into a restricted temporary directory. Never print sensitive rows, user IDs, tokens, or payloads. Summarize headers, row counts, required-key presence, blank-key counts, and relevant types. Remove production data after analysis.
5. Compare contract compatibility, not just file names or sizes. A missing identity key is not a dtype warning; different same-date row counts/schemas can indicate stale or differently generated artifacts.
6. Load the exact production pair through the same pure local helper called by the cloud step. Require reproduction of the exact exception and stack boundary. Compare a staging pair or schema-compatible input to isolate the contract difference. Avoid cloud entrypoints that can publish or checkpoint during import/execution.
7. Trace missing-state handling through the first subsequent dereference, branch, and external side effect. Check whether `None` or empty state triggers a full upload/resync. A null-safe log fix may expose a large replay. Broad catches can collapse access errors, corruption, and missing objects into the same bootstrap path.
8. Correlate object timestamps with execution IDs, step statuses, processing arguments, and pipeline versions. Do not claim that a version caused drift without comparing its actual definition and code/image references. A successful upstream step does not prove downstream compatibility.

## Remediation safety

Report exact object keys, metadata, schemas, reproduced failures, and step statuses separately from hypotheses. Do not mix staging snapshots into production state or silently omit removals when the previous snapshot lacks the required identity. A safe resolution may require restoring a compatible historical snapshot, an explicitly approved bootstrap/full replay, or a reconciliation/migration plan. Do not start jobs, publish data, mutate checkpoints, or modify remote state during read-only investigation unless authorized.

## Privacy-safe CSV signature probe

```python
import csv
from pathlib import Path

path = Path("/secure-temp/exact_snapshot.csv")
with path.open(newline="", encoding="utf-8") as stream:
    reader = csv.reader(stream)
    columns = next(reader)
    rows = sum(1 for _ in reader)
print({"file": path.name, "rows": rows, "column_count": len(columns),
       "identity_present": "user_id_category" in columns, "columns": columns})
```

Only print the full header if column names are non-sensitive; otherwise report required-column membership and a schema fingerprint.
