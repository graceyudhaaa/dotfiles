# Date-partitioned ProcessingInput discovery

## Failure pattern

A Processing task writes a canonical artifact below a stable local/S3 output root:

```text
extracted_reviews/YYYY/MM/DD/extracted_reviews.csv
```

A downstream ProcessingInput mounted from the stable prefix can include multiple execution dates. A selector that recursively searches for the filename but accepts only one match may report a misleading missing-file error when history exists.

## Runtime selector contract

1. Recursively find only the canonical artifact filename.
2. Parse contiguous path components matching valid `YYYY/MM/DD` dates.
3. If every candidate is date-partitioned, select the one from the newest date.
4. Reject mixed dated/undated candidates and multiple candidates in the newest partition as ambiguous.
5. Preserve stable pipeline destinations; do not interpolate an execution date into the pipeline definition.
6. Reuse the selector in every downstream consumer of date-partitioned outputs, not only the first failing task.

## Regression recipe

Create two fixtures such as:

```text
input/2026/08/10/extracted_reviews.csv
input/2026/08/11/extracted_reviews.csv
```

Run the task with the canonical filename and assert that the `2026/08/11` file is consumed. Also retain a test with a dated candidate plus an unrelated undated candidate and assert a clear ambiguity error. Repeat the contract for the next downstream artifact (`classified_reviews.csv`) so the pipeline does not fail at the following step after classification is repaired.
