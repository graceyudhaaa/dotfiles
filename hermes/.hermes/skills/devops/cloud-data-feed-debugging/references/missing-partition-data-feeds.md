# Missing Partition Data Feed Reference

## Reproduction

For a DuckDB parquet reader that receives date globs, first reproduce the exact reader behavior with a local nonexistent glob:

```python
con.execute("SELECT file FROM glob(?)", ["/tmp/not-created-*.parquet"]).fetchall()
# []

con.execute(
    "SELECT * FROM read_parquet(?, union_by_name = true)",
    [["/tmp/not-created-*.parquet"]],
).fetchall()
# IOException: no files found
```

This demonstrates why unmatched globs must be resolved before `read_parquet`.

## Diagnosis checklist

- Count the repeated tracebacks and classify the terminal exception.
- Confirm the upstream extraction returned rows.
- Capture the generated time window and every generated partition glob.
- Enumerate objects with the authenticated S3/client path.
- Distinguish zero objects from access denied, wrong prefix, and unreadable/schema-invalid files.
- Check whether the caller has an intentional fallback when the enrichment result is empty.

## DuckDB pattern

Configure the connection-scoped S3 secret first. Enumerate each glob with `SELECT file FROM glob(?)`, flatten only matched files, and return a typed empty DataFrame if no files match. Otherwise pass the matched file list to `read_parquet(..., union_by_name = true)`. Keep the read inside `try/finally` so owned connections close on both empty and non-empty paths.

Do not use `allow_missing_files` unless a minimal probe confirms support in the pinned DuckDB version; option names vary by release.

## Regression coverage

The focused test should assert that a completely absent partition returns no rows with the expected columns. Preserve tests for an existing fixture, mixed existing/missing globs, CDC deduplication, delete filtering, and the caller’s fallback merge behavior.
