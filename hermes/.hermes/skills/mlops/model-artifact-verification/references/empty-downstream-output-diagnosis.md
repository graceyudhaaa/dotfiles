# Empty Downstream Output Diagnosis

Use this reference when a SageMaker downstream step opens an expected JSON artifact but reports zero records.

## Evidence sequence

1. Read the producer task and identify the exact writer path, filename, top-level JSON type, and whether empty output is possible.
2. Trace the pipeline graph from producer `ProcessingOutput` to consumer `ProcessingInput`; confirm the local mount directory and filename are identical.
3. Inspect the producer logs immediately before serialization. Capture:
   - input/eligible entity count;
   - entities with candidates;
   - per-entity result count or aggregate count;
   - final flattened count;
   - output path and JSON shape.
4. Read the actual artifact when available. Distinguish `[]`, `{}`, `null`, blank content, malformed JSON, and a non-empty object rejected by a schema filter.
5. Read the consumer loader and validation path. Record whether it rejects empty collections, filters records, or expects a specific key.
6. Compare the producer's semantic contract with the consumer's accepted contract. Do not infer that a successful producer validation means usable downstream data exists.

## Decision table

| Observed artifact | Likely boundary | Next check |
|---|---|---|
| Missing file | output publication or mount | ProcessingOutput/Input names and local paths |
| Blank or malformed | writer failure/truncation | writer error handling and file size |
| `[]` | valid empty producer result | candidate retrieval, filters, model scores, eligible count |
| `{}` or `null` | serializer/schema mismatch | producer format and consumer loader |
| Non-empty but loaded as zero | consumer filtering/schema | required keys, record validation, normalization |

## Recommendation-specific trap

A formatter often flattens per-user results with logic equivalent to:

```python
[
    {**record, "parameters_user_id": user_id}
    for user_id, records in results.items()
    if records
    for record in records
]
```

If every user has no candidates, this correctly produces `[]`, but it can hide the reason unless counts are logged. A validator that marks “no recommendations generated” as success allows the inference step to complete while the report step fails later with a generic empty-data error.

## Contract choices

Choose and test one policy:

- **Empty is invalid:** fail in the producer with a domain-specific error containing counts and filter/model context; do not publish an apparently successful empty artifact.
- **Empty is valid:** publish an explicit empty-result schema and make the report generator produce a successful empty report with an observable status.

Avoid silently changing only the downstream evaluator: that can turn a model, index, or filtering outage into a misleading successful pipeline run.
