# Container image version skew in SageMaker/cloud processing pipelines

## When to suspect it

A downstream step fails on a contract its own code enforces, e.g.:

```
ValueError: Classified review data is missing required columns: source, review_id
  File "/opt/ml/processing/input/code/insert_redshift.py", line 105, in prepare_sentiment_data
```

The insert step requires columns the classify step should have produced. The
current branch already contains BOTH the producer fix and the consumer
requirement — the running image does not.

## Diagnostic signature

- All task scripts ship in ONE image (Dockerfile `COPY ./pipelines ...`), so
  HEAD cannot have a half-updated task pair. A mismatch between what one task
  emits and what the next enforces ⇒ the image predates the commit that
  introduced the contract.
- Verify: `git log --all --oneline -- <producer_task> <consumer_task>` — if the
  emit-side change and the consume-side change landed in the same commit
  (e.g. `feat: enhance sentiment data processing with identity preservation`),
  a stale image is the prime suspect, not a current-branch logic bug.
- The error surfaces at the WRONG step: upstream silently writes the
  pre-contract artifact, downstream (already updated in the same commit)
  rejects it. Trace producer → artifact → consumer, never just the failing
  function.

## Fix, in two parts (do both)

1. Redeploy path (the actual fix): rebuild + push the image from the current
   branch, re-run the pipeline. In GitLab-CI-driven repos that is the manual
   `build_docker_<env>` → `trigger_pipeline_<env>` chain.
2. Hardening guard: make the same failure fail EARLY and LOUDLY at the
   producing step, before any expensive work (LLM calls, batch processing):
   - Add a validation helper on the producer (e.g.
   `_validate_identity_columns(reviews)`) that raises with a message naming
   the downstream contract ("missing identity columns required by the insert
   step: review_id, source").
   - Call it before model/batch work, and after cheap structural checks
   (text-column presence, path traversal) so existing traversal/format tests
   keep their behavior.

## TDD sequence (proved out in the playstore-review repo)

1. New test: input missing the required fields → ValueError, AND the fake LLM
   was never called (asserts fail-early, not just the exception).
2. Observe RED: no exception raised, LLM called.
3. Add the guard; observe GREEN.
4. Update legacy fixtures that simulated pre-contract input: add the required
   fields to their DataFrames (production extraction now always emits them).
   Expect a burst of failures after the guard — they are the tests that were
   encoding the old broken contract, not regressions. Update fixture column
   expectations (e.g. empty-result schema now includes identity columns).
5. Run the focused file, then the full suite; report lint/type separately.

## Expired-credentials limitation

When `aws sts get-caller-identity` returns ExpiredToken and you cannot inspect
the live execution (image tag in the execution config, S3 artifact columns),
say so explicitly and base the conclusion on the code-path analysis. Label
live confirmation (classify output columns, Redshift merge) as pending, not
verified.

## Session case (2026-08-28, DWH-5736 playstore-review)

- Error: insert step `prepare_sentiment_data` rejected `classified_reviews.csv`
  lacking `source`/`review_id`.
- Commit `20cf952` added identity preservation (producer) and the natural-key
  requirement (consumer) together; the deployed image predated it.
- Fix committed as `eb281ba`: `_validate_identity_columns` in the classify task
  fails before any Gemini call; 20 classify tests (1 new RED→GREEN, 6 fixture
  updates), 82 total pass, ruff+ty clean via `uvx` fallback.
- Incident documented in the Obsidian ticket with evidence, root cause,
  redeploy path, rollback (revert guard or pin image), and redacted
  verification status per the user's production-findings convention.
