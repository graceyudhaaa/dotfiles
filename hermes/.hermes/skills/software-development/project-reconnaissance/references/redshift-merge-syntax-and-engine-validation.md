# Redshift MERGE syntax, engine-side SQL validation, and CI trigger decoupling

Session-derived patterns from the playstore-review pipeline (DWH-5736, 2026-08-28,
final segment). Complements `redshift-writer-contract-offline-testing.md` (offline
fakes) — this file covers what offline tests CANNOT prove: engine syntax.

## 1. Redshift MERGE: the target table takes NO alias

AWS docs (r_MERGE): `MERGE INTO target_table USING source_table [ [ AS ] alias ]`
— only the SOURCE may carry an optional `[AS] alias`. The target must be
referenced by its real name.

Production failure observed:

```
psycopg2.errors.SyntaxError: syntax error at or near "AS" in context
  "MERGE INTO "mlengineer_stg"."sentiment_data" AS", at line 1
LINE 1: MERGE INTO "mlengineer_stg"."sentiment_data" AS target
```

`MERGE INTO {target} AS target ... USING {staging} AS staging` is PostgreSQL
habit that Redshift rejects at the target position. Fix: drop BOTH aliases and
reference the tables by their (unique) names:

```sql
MERGE INTO "mlengineer_stg"."sentiment_data"
USING "stage_<uuid>"
ON "mlengineer_stg"."sentiment_data".source = "stage_<uuid>".source
   AND "mlengineer_stg"."sentiment_data".review_id = "stage_<uuid>".review_id
WHEN MATCHED THEN UPDATE SET content = "stage_<uuid>".content, ...
WHEN NOT MATCHED THEN INSERT (id, source, ...) VALUES ("stage_<uuid>".id, ...)
```

This is safe because the staging relation is a session temp table created as
`CREATE TEMP TABLE stage_<uuid> (LIKE target)` — the name is unique per run, so
no alias is needed to disambiguate.

Contract-test it by rendering the formatted statement (format placeholders
with quoted identifiers) and asserting: starts with `MERGE INTO "schema"."table"`,
contains `USING "stage_..."`, and contains neither `AS target` nor `AS staging`.

## 2. Engine-side validation: execute + rollback against the real database

Offline tests cannot catch engine syntax differences (this session's lesson:
the SQL rendered fine and all unit tests passed; only the real engine rejected
the alias). When a user is "tired of rerunning" and demands certainty:

1. Render the EXACT statement the pipeline builds (same psycopg2 `sql.SQL`
   composition, same identifiers) inside a real connection to the target
   engine. `psycopg2.sql.*.as_string(conn)` needs a REAL connection — there is
   no offline way to render multi-part identifiers (see the offline-testing
   reference for the seams that DO work in unit tests).
2. Run the full execution sequence the pipeline runs — LOCK TABLE → CREATE
   TEMP TABLE (LIKE target) → INSERT → the statement under test — inside a
   transaction, then `conn.rollback()`.
3. Verify a positive effect BEFORE rollback (e.g. `SELECT COUNT(*) ... WHERE
   key = 'verify-...'` returns 1) so the test proves the statement executed,
   not merely parsed.
4. Report: `FULL MERGE SEQUENCE EXECUTED + ROLLED BACK — SUCCESS`. Zero side
   effects by construction; the rollback makes it safe against staging AND
   production engines given a read-capable credential.

Do not settle for `EXPLAIN` as the parse check — it fails with
UndefinedTable for the staging relation that only exists inside the pipeline's
transaction, which is a false negative, not a syntax signal.

## 3. CI/CD: decouple manual environment triggers from image builds

Pattern: environment trigger jobs (upsert + start) that must run REGARDLESS of
whether the image build succeeded. Give them NO `needs:` edge and no
`artifacts: true` consumption:

```yaml
trigger_pipeline_prd:
  <<: *pipeline_trigger
  stage: trigger
  variables:
    ENV_SUFFIX: "prd"
  rules:
    - if: '$CI_COMMIT_BRANCH == "main"'
      when: manual
    - when: never
```

Safety + correctness notes:
- The trigger resolves the image tag from the repo-pinned config
  (`config/settings.toml`), not from build artifacts — verify the pipeline
  entrypoint reads repo-local config before removing `needs`, or the trigger
  silently uses a stale tag.
- Stage ordering still gates: `build` and `migrate` stages complete first, so
  a schema migration job placed in an earlier stage still runs before the
  trigger — decoupling `needs` does NOT mean parallel-with-build.
- Contract test: assert `"needs:" not in <job block>` and
  `"build_docker_*" not in <job block>`; keep asserting the manual/never rules.
- Terminal `when: never` stays mandatory so an unmatched pipeline source can
  never expose the manual job.

## Related

- Offline writer testing (fake seams that work): `redshift-writer-contract-offline-testing.md`
- Artifact-vs-schema triage + CI migration job: `redshift-ddl-migration-gitlab-ci.md`
- Stale-artifact shadowing: `sagemaker-stale-artifact-shadowing.md`
