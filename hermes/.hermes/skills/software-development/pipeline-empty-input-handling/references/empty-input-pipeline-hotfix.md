# Empty-input pipeline hotfix reference

Validated pattern from the `gandalf-sagemaker` user-inference pipeline:

- The shared feature-store layer wrapped `EmptyFeatureException` in `RuntimeError`. The user-specific feature-store subclass inspected `error.__cause__` and handled only `EmptyFeatureException`; unrelated `RuntimeError` values were re-raised.
- On an empty result, the retrieval task printed `User feature dataframe is empty; skipping inference.`, wrote empty `users_features.parquet` and `prev_ads.parquet`, and returned successfully.
- The inference task read those artifacts before model-handoff verification and returned before loading models when either dataframe was empty.
- The evaluation task checked for a missing or empty inference artifact before constructing its report generator and skipped with a stage-specific message.
- Verification used focused pytest tests, `python -m compileall`, `git diff --check`, and Ruff on the new tests. The full suite was also run; unrelated pre-existing OpenSearch failures were reported separately rather than fixed in the hotfix.

Preferred regression coverage:

1. Empty-feature exception is converted to an empty dataframe for the affected pipeline only.
2. A successful empty dataframe follows the same path.
3. An unrelated error remains an error.
4. Downstream task contracts assert artifact materialization and early skips.
