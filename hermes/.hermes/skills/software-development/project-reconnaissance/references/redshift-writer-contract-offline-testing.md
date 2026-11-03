# Redshift writer contract: shared kwargs, error progression, offline tests

Session-derived pattern from the playstore-review pipeline (DWH-5736, 2026-08-28).

## Symptom

```
TypeError: merge_df_to_redshift() got an unexpected keyword argument 'if_exists'
  File "insert_redshift.py", line 237, in run_insertion
    return writer(df=..., table=..., schema=..., dbname=..., if_exists="merge")
```

## Root cause

An orchestrator (`run_insertion`) calls its injected `writer` with a SHARED
keyword contract (`if_exists`), but the concrete production writer's signature
did not declare it. Local tests used `lambda **kwargs` writers that absorb any
keyword, so the contract mismatch was invisible offline and only surfaced in
the real Processing job.

## Fix pattern

Add the contract keyword to the concrete writer with a guard so a mismatch
fails fast with intent:

```python
def merge_df_to_redshift(df, *, table, schema, dbname, connection_factory=None,
                         if_exists: str = "merge") -> int:
    if if_exists != "merge":
        raise ValueError(
            f"merge_df_to_redshift supports only if_exists='merge', got {if_exists!r}")
    if df.empty:
        return 0
    ...
```

Do not silently accept values the function cannot honor (e.g. `"append"` on a
function that always MERGEs) — a writer named `merge_*` that ignores `if_exists`
would corrupt idempotency assumptions.

## Error-progression signal (worth recognizing)

Across consecutive reruns of the same pipeline, the traceback line moved
DEEPER each time: CSV validation (line 105) → writer call site (line 237).
That progression is evidence the earlier fixes worked — the artifact was then
read correctly and the failure reached the database layer. When a user pastes
a NEW error after a fix, compare the failing frame: later in the stack =
progress, not regression.

## Offline testing of psycopg2-backed writers (proved out, 4 iterations)

Testing `merge_df_to_redshift` with a fake connection/cursor fails in the SQL
rendering layer, not the fake itself:

- `psycopg2.sql.Identifier.as_string(cursor)` calls C-level
  `ext.quote_ident(name, context)` which requires a REAL connection/cursor
  object. A fake cursor with `.connection.quote_ident` does NOT satisfy it —
  the C extension type-checks the argument. Do not go down the fake-connection
  path.
- `cursor.as_string(...)` delegation is not consulted for the Identifier
  leaf; patching `psycopg2.sql.Composable.as_string` classmethod also does
  not take effect (it is a classmethod on the base).
- `psycopg2.extras.execute_values(cursor, insert_sql.as_string(cursor), rows)`
  evaluates `as_string` BEFORE the call, so stubbing `execute_values` alone is
  insufficient.

Working recipe — patch the two rendering/execution seams:

```python
def test_merge_df_to_redshift_accepts_writer_contract(monkeypatch):
    from pipelines.tasks.insert_redshift import merge_df_to_redshift

    executed = []
    monkeypatch.setattr(
        "psycopg2.sql.Identifier.as_string",
        lambda self, _context: '"' + ".".join(self._wrapped) + '"',
    )
    monkeypatch.setattr(
        "psycopg2.extras.execute_values",
        lambda _cursor, _sql, _rows: None,
    )

    class FakeCursor:
        def execute(self, statement):
            executed.append(str(statement))
        def __enter__(self):
            return self
        def __exit__(self, *_exc):
            return False

    class FakeConnection:
        def cursor(self):
            return FakeCursor()
        def commit(self):
            pass
        def rollback(self):
            pass
        def close(self):
            pass

    merged = merge_df_to_redshift(
        frame, table="sentiment_data", schema="mlengineer_stg",
        dbname="panameraods_indonesia", connection_factory=FakeConnection,
        if_exists="merge",
    )
    assert merged == len(frame)
    assert any("LOCK TABLE" in s for s in executed)
    assert any("CREATE TEMP TABLE" in s for s in executed)
```

Assert on the executed statements (`LOCK TABLE`, `CREATE TEMP TABLE`) rather
than on row effects — the fake cannot execute real SQL, but it proves the
merge control flow ran and the signature accepted the contract kwargs.

## Related

- Artifact/schema triage: `references/redshift-ddl-migration-gitlab-ci.md`
- Stale-artifact shadowing: `references/sagemaker-stale-artifact-shadowing.md`
- Image version skew: `references/sagemaker-image-version-skew.md`
