# Redshift MERGE loads: syntax, engine validation, and psycopg2 testing seams

## Redshift MERGE alias rule (the #1 gotcha)

Per AWS docs, syntax is:

```
MERGE INTO target_table
USING source_table [ [ AS ] alias ]
ON match_condition
[ WHEN MATCHED THEN UPDATE SET ... | WHEN NOT MATCHED THEN INSERT ... ]
```

- The TARGET table takes **NO alias**. `MERGE INTO "tbl" AS target` fails with
  `psycopg2.errors.SyntaxError: syntax error at or near "AS"` — this is the
  exact error, and it appears at the MERGE execute line, not during rendering.
- Only the SOURCE may have an optional `[ AS ] alias`; simplest is no alias at
  all — reference both tables by their real (quoted) names. A uniquely named
  staging temp table (`stage_<uuid>`) makes collisions impossible.
- `sql.SQL("...").format(target=..., staging=...)` renders identifiers at
  runtime; keep the template's column references parameterized
  (`{target}.source = {staging}.source`), never hardcode an alias.

## Engine-validate before claiming fixed

Unit tests assert the string; the engine decides. When the user is fatigued by
reruns, prove it against the real database inside a transaction you ROLL BACK
(zero side effects):

```python
# connect via the project's credential helper; autocommit=False
cur.execute(LOCK TABLE target)                          # serialize like the task
cur.execute(CREATE TEMP TABLE stage (LIKE target))      # real schema copy
execute_values(cur, insert_sql, rows)                   # one sample row
cur.execute(merge_sql)                                  # THE statement that failed
cur.execute(SELECT COUNT(*) FROM target WHERE review_id = '<probe>')  # expect 1
conn.rollback()                                         # nothing persisted
```

- `EXPLAIN <merge>` fails until the staging table exists in-session, so the
  full-sequence rollback is the definitive check (staging is created by the
  task itself).
- A probe row with a unique key (e.g. `verify-review-id`) makes the match
  check unambiguous and the rollback guarantee verifiable.

## psycopg2 SQL-composition testing seams

- `sql.Identifier.as_string(context)` requires a REAL connection/cursor —
  rendering goes through C-level `ext.quote_ident`. `as_string(None)` raises
  `TypeError: argument 2 must be a connection or a cursor`. Faking the cursor's
  `as_string`/`connection.quote_ident` methods does NOT help (Composable
  renders leaf components, not cursor methods).
- Working fake seams (test the control flow, not the rendering):
  - monkeypatch `psycopg2.sql.Identifier.as_string` →
    `lambda self, _c: '"' + ".".join(self._wrapped) + '"'`
  - monkeypatch `psycopg2.extras.execute_values` → no-op lambda
  - FakeCursor.execute records statements; assert `LOCK TABLE` / `CREATE TEMP
    TABLE` appear. Or use the real-engine rollback above and skip the fakes.

## Writer-contract mismatch (sibling failure mode)

A shared runner (`run_insertion`) calls the writer with a uniform signature
(`df=..., table=..., schema=..., dbname=..., if_exists="merge"`). A concrete
writer that omits `if_exists` fails at runtime with
`TypeError: merge_df_to_redshift() got an unexpected keyword argument
'if_exists'` — AFTER all upstream steps succeeded, so it reads like a
regression. Keep every concrete writer's signature aligned with the shared
contract; accept the kwarg and validate the only supported value (`"merge"`).

## Session case (2026-08-28, playstore-review)

- `cc1e97c`: added `if_exists: str = "merge"` to `merge_df_to_redshift`.
- `dca54c7`: removed `AS target` from `MERGE_SQL`; rendered statement verified
  with real identifiers, then the full LOCK→TEMP→INSERT→MERGE sequence
  executed against live stg Redshift and rolled back
  (`rows matched after merge: 1`). 86 tests pass; contract test asserts
  `AS target` absent from both the template and the rendered statement.
