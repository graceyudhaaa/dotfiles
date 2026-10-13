# Runtime archival pipeline contracts

Use this reference when a scheduled cloud pipeline writes date-partitioned artifacts.

## Stable graph / runtime key split

Pipeline graph code should provide one stable output root:

```python
ProcessingOutput(
    source="/opt/ml/processing/output/models",
    destination=f"{s3_output_uri}/models/",
)
```

The Processing task owns the runtime prefix:

```python
def archival_output_dir(output_dir: Path, export_date: date | None = None) -> Path:
    export_date = export_date or datetime.now(UTC).date()
    return output_dir / export_date.strftime("%Y/%m")
```

For a 2026-09-13 execution, a model written below that directory lands under a key such as:

```text
s3://bucket/models/2026/09/model.onnx
```

Tower-specific exporters may append `users/user_tower.onnx` or `ads/ad_tower.onnx` below the same prefix.

## Verification recipe

1. Change the focused test expectation before production code.
2. Run the focused test and confirm RED because the old granularity is still produced.
3. Change only the formatter, then run the focused suite and the broader pipeline suite.
4. Search source and tests for stale `%Y/%m/%d`, static date literals, and date-dependent graph paths.
5. AST/source-contract checks should confirm that the task contains date formatting and the pipeline does not.
6. Keep `upsert_pipeline()` and scheduled `start_existing_pipeline()` separate; importing the pipeline module must not publish or start anything.

Ad-hoc verification is supplemental evidence. Use an OS-safe `/tmp/hermes-verify-*.py` script with the project interpreter, print an explicit `AD_HOC_VERIFY_PASS` marker, and clean it in a separate command. Do not report that as “suite green.”
