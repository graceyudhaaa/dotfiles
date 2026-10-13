# Artifact-discovery shadowing in date-partitioned pipeline prefixes

## Symptom

A consumer step rejects an artifact with an OLD schema (e.g. `missing required
columns: source, review_id`) even though the producer's newest output has the
new schema. The error surface is identical to image version skew — the first
hypothesis people reach for — but the artifact itself is fine.

## Actual root cause

A legacy UNPARTITIONED file sits at the S3 prefix root, next to the
date-partitioned per-execution outputs:

```
s3://bucket/.../classified_reviews/classified_reviews.csv          # 2026-08-11, old header
s3://bucket/.../classified_reviews/2026/08/28/classified_reviews.csv  # fresh, correct header
```

The consumer's discovery function checked `root / input_filename` FIRST and
returned it immediately — the stale root file shadowed the fresh dated
artifact. The producer/consumer code on the branch was never the problem.

## Evidence-gathering (2 commands, decisive)

```bash
aws s3 ls s3://<prefix>/classified_reviews/ --recursive          # see both layouts
aws s3 cp s3://<prefix>/classified_reviews/classified_reviews.csv - | head -1   # header of the file discovery picks
aws s3 cp s3://<prefix>/classified_reviews/2026/08/28/classified_reviews.csv - | head -1
```

Compare headers: the file `_discover_input_csv` would select (root-first) vs
the newest dated partition. Header mismatch = shadowing, not image skew.

## Discovery-order rule

When a prefix accumulates dated partitions AND legacy root files, discovery
MUST prefer the newest date-partitioned candidate:

1. Collect all candidates matching the filename.
2. Filter to candidates with a valid `YYYY/MM/DD` partition FIRST — the shared
   latest-partition helper (`select_latest_date_partition`) raises on mixed
   dated+undated candidate sets, so it must never see the root file.
3. If dated candidates exist, return the latest (this is what the classify
   step's discovery already did — mirror it in every consumer).
4. Only fall back to `root / input_filename` when no dated candidate exists.

## Cleanup caveat

The IAM role may lack `s3:DeleteObject` (AccessDenied on `aws s3 rm`). Do not
block the fix on deletion — make the code ignore the root-level file instead.
The stale object is then harmless; someone with write access can remove it
later.

## TDD

- New test: fixture with a stale root-level CSV + a fresh dated partition →
  assert discovery returns the DATED path. Observe RED (returns root file),
  then GREEN.
- Existing "ambiguous inputs" tests need revisiting: undated file + dated
  partition now resolves deterministically instead of raising; keep a
  genuinely-ambiguous case (multiple dated partitions, distinct dates resolve
  to latest) to retain coverage of the helper's error path.

## Session case (2026-08-28, playstore-review, commit cd929d9)

`insert_redshift.py._discover_input_csv` returned the root-level
`classified_reviews.csv` (2026-08-11, header `content,sentiment,categories`)
before scanning `.../2026/08/28/...` (header
`review_id,source,operation_timestamp,content,sentiment,categories`). The
classify output the user inspected was correct; the insert step read the wrong
file. This SUPERSEDED the image-version-skew hypothesis (see
`sagemaker-image-version-skew.md`). Fix: `_select_latest_dated_csv` filters to
dated candidates, prefers the newest, falls back to the root file only when
nothing dated exists.
