# Stale-artifact shadowing in date-partitioned S3 pipeline prefixes

## Symptom

A downstream processing step rejects an artifact for missing columns/fields
that the producer demonstrably emits — e.g. the insert step fails with
`ValueError: Classified review data is missing required columns: source, review_id`
while the classified CSV the user inspected HAS those columns.

## Root cause (proved out 2026-08-28, DWH-5736 playstore-review)

The S3 prefix accumulated artifacts across executions. A LEGACY file written
at the prefix root before `YYYY/MM/DD` partitioning was introduced stays in
S3 forever. Discovery logic that checks the root-level file FIRST returns the
stale file and shadows every fresh dated artifact:

```python
requested = root / input_filename
if requested.is_file():
    return requested          # ← stale root file wins over fresh YYYY/MM/DD artifact
```

Evidence pattern:
- `aws s3 ls <prefix> --recursive` shows BOTH `prefix/classified_reviews.csv`
  (old date) and `prefix/YYYY/MM/DD/classified_reviews.csv` (fresh date).
- `aws s3 cp` both to stdout and compare headers: root file has the old
  schema, dated file has the new schema.
- The user's claim that producer output is correct is the decisive clue —
  container image version skew cannot explain it.

## Fix (code, not deletion)

The IAM role often lacks `s3:DeleteObject` (AccessDenied). Do not block on
deletion — make discovery ignore the stale layout:

1. rglob for the filename; keep only candidates carrying a `YYYY/MM/DD`
   partition (filter with the shared `_date_partition` helper).
2. If dated candidates exist, return
   `select_latest_date_partition(dated, root)`.
3. Only if none are dated, fall back to `root / input_filename` when present.

### Shared-helper pitfalls (`select_latest_date_partition`)

- Raises RuntimeError when the candidate set MIXES dated and undated files —
  it requires ALL candidates to be partition-valid. Filter to dated
  candidates BEFORE calling it, or the stale root file makes it reject the
  whole set (observed failure mode).
- Multiple files sharing the same latest date silently return the first one
  (no error); same-date duplicates are not detected.

## TDD sequence (proved out)

1. Test: stale root CSV (old header) + dated CSV (new header) → discovery
   returns the DATED path. Observe RED (returns root path).
2. Implement dated-first logic. Observe GREEN.
3. Update legacy ambiguity tests: "dated + undated elsewhere" now resolves
   deterministically to the dated file instead of raising; keep a
   distinct-dates case proving latest-date selection still works.

## Relationship to image version skew

Same downstream symptom, different mode. Only suspect image skew (task pair
updated in one commit but running image predates it) AFTER the S3 listing
rules out stale-artifact shadowing. See
`references/sagemaker-image-version-skew.md` for the skew mode, its
early-fail guard pattern, and the GitLab CI manual migration-job pattern
(manual-only `migrate` stage job restricted to main, terminal `when: never`,
idempotent script; CI contract tests must assert template-anchor contents via
the `ci_text.index(".template:") ... ci_text.index("<job>:")` slice because
`stage`/`script` live in the template, not the job body).
