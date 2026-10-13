# Redshift DDL migration: artifact-vs-schema triage and GitLab CI wiring

Session-derived pattern from the playstore-review pipeline (DWH-5736, 2026-08-28).

## Part 1 — Artifact error vs schema error (do not misattribute)

A consumer step can fail on "missing required columns" while the user hands you
table DDL as the suspected fix. Triage by WHERE the failure is in the stack:

- If the trace fails in CSV/artifact validation (e.g. `prepare_sentiment_data`
  checking `REQUIRED_COLUMNS`) BEFORE any database connection, the problem is
  the artifact (S3/CSV), not the table. The DDL is irrelevant to that error.
- The DDL matters one layer later — at the SQL statement that references the
  columns (`MERGE ... ON target.source = staging.source`). If that line is
  never reached, schema is a PREREQUISITE for a later environment, not the
  cause of the current failure.
- Say both out loud: "rebuild + rerun fixes THIS error; run the migration
  before the prd pipeline runs."
- General rule: when an ETL/ingest step fails before the DB call, treat schema
  DDL as a downstream prerequisite unless the trace actually reaches the DB
  statement.

## Part 2 — Applying a one-shot idempotent DDL migration

When the user authorizes a live ALTER TABLE (production or staging), prefer a
temporary idempotent script over raw `psql`:

1. Connect using the project's own credential path
   (`scarlet_mlops.utils.redshift.get_secret_redshift()` under `uv run`) —
   never commit DB credentials, never hardcode connection strings.
2. Before altering, query `information_schema.columns` for
   `(table_schema, table_name)` and collect existing column names.
3. `ALTER TABLE "schema"."table" ADD COLUMN "col" TYPE` only for missing
   columns (idempotent; safe to re-run after a partial success).
4. Commit, then re-query information_schema and print the before/after column
   lists as the verification read-back. Report `ADDED=[...] DONE`.
5. Write the script to a temp path, run it, delete it. Keep the legacy-row
   data backfill as a SEPARATE explicit step (dry-run first) — schema change
   and data migration are different blast radii.

## Part 3 — Wiring the migration into GitLab CI as a manual job

Reuse the repo's existing idempotent migration module (e.g.
`playstore_review.backfill_redshift_review_identity --env prd --execute`) in a
new `migrate` stage job rather than inlining DDL in YAML. Safety contract:

- New stage between `build` and `trigger`: `stages: [build, migrate, trigger]`.
- Job inherits a template mirroring the existing trigger job's env setup
  (`python:3.12-slim`, uv install, `uv sync --locked --no-install-project`,
  ARTIFACTORY_EMAIL/TOKEN as uv index credentials), so it runs without a
  Docker image build.
- Rules: `if: '$CI_COMMIT_BRANCH == "main"'` + `when: manual`, followed by a
  terminal `when: never` — a production DDL job must never fire automatically
  or on feature branches.
- `environment: name: production` for visibility/approval integration.

### CI contract test pattern (std-lib only, no PyYAML in test deps)

The repo's `test_ci_config_contract.py` extracts job blocks with a regex:

```python
def _job_block(ci_text: str, job_name: str) -> str:
    match = re.search(
        rf"^{re.escape(job_name)}:\n(?P<body>(?:^[ \t].*(?:\n|$))*)",
        ci_text, re.MULTILINE)
    assert match, f"missing CI job: {job_name}"
    return match.group("body")
```

Pitfall hit this session: a job that inherits `stage:` from an anchor
(`<<: *template`) does NOT contain `stage: migrate` in its own block — the
anchor holds it. Assert against the template slice instead:

```python
template_start = ci_text.index(".redshift_migration_template:")
template_end = ci_text.index("migrate_redshift_prd:", template_start)
assert "stage: migrate" in ci_text[template_start:template_end]
assert "backfill_redshift_review_identity" in ci_text[template_start:template_end]
job = _job_block(ci_text, "migrate_redshift_prd")
assert "<<: *redshift_migration" in job
assert 'ENV_SUFFIX: "prd"' in job
assert "if: '$CI_COMMIT_BRANCH == \"main\"'" in job
assert "when: manual" in job
assert "when: never" in job
```

Follow TDD: add the contract test first (RED — missing stage/job), then the
YAML (GREEN). Validate the YAML with a parser (e.g. `uvx --from pyyaml
python -c "import yaml; ..."`), run the focused contract test, then the full
suite, then `git diff --check`. Do not pass `.gitlab-ci.yml` to `ruff` — it is
not a Python target (330 false positives observed).
