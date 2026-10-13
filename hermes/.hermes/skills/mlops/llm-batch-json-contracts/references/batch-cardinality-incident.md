# Batch cardinality incident — playstore-review classify step (2026-08-31)

## Symptom

SageMaker classify step aborted on batch 3/6 (rows 40-59); batches 1-2 succeeded:

```
File "/opt/ml/code/playstore_review/prediction/predict.py", line 195, in predict
ValueError: Model returned an unexpected number of results: expected 20, got 25
RuntimeError: Failed to process batch 3/6: Model returned an unexpected number of results: expected 20, got 25
RuntimeError: Review classification failed: Failed to process batch 3/6: ...
```

## Root cause (two layers)

1. **Direct trigger — strict cardinality check added by a hardening commit.**
   Before the check, `zip(batch_data, batch_results)` silently truncated excess
   model results (5 rows dropped, sentiment/category misaligned). The check
   converted a silent data-loss bug into a loud pipeline failure.
2. **Underlying defect — ambiguous batch payload.** `predict()` sent bare
   newline-joined review text with no per-review identifier and expected the
   model to split it back into exactly N results. The prompt
   (`NOVA_PRO_20250214`) documented an indexed line format
   (`[0] review`, `[1] review`, ... with an `index` field per result) that the
   code never sent. Gemini returned 25 results for a 20-row batch.

Why "sudden": model line-counting variance, plus the strict check had never
been exercised against live Gemini. Locally the defect was invisible because
the text cleaner (`' '.join(text.split())`) collapses embedded newlines to
spaces, so multi-line review fixtures still produced clean single-line payloads
and any line-counting repro passed spuriously.

## Fix

- `_indexed_batch_text()`: payload lines rendered as `[0] review one\n[1] review two`
  (per-batch 0-based, matching the format the prompt already documents).
- `_indexed_results()`: model results mapped to reviews by their integer
  `index` field, with guards for missing / non-integer / duplicate indices.
  Positional `zip` removed.
- Strict cardinality check kept as a guard (over-counting still fails loudly).

## Verification

- Regression tests observed RED against the original code, GREEN after the fix:
  - `test_predict_aligns_results_by_index_when_model_reorders` — model returns
    results in reverse order; index alignment keeps every review correctly
    labeled (positional zip mislabels).
  - `test_predict_still_rejects_when_model_returns_extra_results` — the
    20→25 over-count mode still fails loudly.
- Payload assertions in the pipeline-task test updated to the indexed format
  (e.g. `"[0] good app\n[1] needs work"`).
- Full suite green, ruff + ty clean (uvx). No live Gemini/SageMaker call;
  staging re-run pending.

## Reusable lessons

- Assert the EXACT payload string in tests — the payload format is part of the
  contract, and the model aligns to it.
- When a fake LLM drives the repro, it must parse the payload format the code
  actually sends and reproduce the failure mode (over-count / under-count /
  reorder). A fake that splits the sanitized payload will pass spuriously.
- Before a provider switch (Nova → Gemini), diff the prompt contract against
  the payload construction code; a prompt that documents indexed input the
  code never sends is a latent cardinality bug.
