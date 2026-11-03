# Inference data-quality metrics with training references

Use this when a SageMaker model page must show inference quality rates compared with a training-data baseline.

## Data population and reference

Keep the scored population distinct from the reference population:

- Numerator and denominator for prediction-quality rates come from the current inference predictions.
- Training data supplies reference statistics only where the metric definition calls for them.
- For model-specific outliers, group the training target (for example, `item_price`) by the same model/category key used by inference predictions. Compute Q1 and Q3 from that training group, then flag inference prices below `Q1 - 1.5 * IQR` or above `Q3 + 1.5 * IQR`.
- Compute the overall outlier fraction as inference outlier rows / inference rows evaluated. Compute each model's rate with that model's inference rows as denominator.
- If an inference category has no training baseline, fail explicitly or implement a clearly named and separately tested fallback. Never silently calculate thresholds from the inference batch or a global unrelated group.

## Pipeline wiring

1. Confirm the preprocessing output contains the actual training rows and the required category and target columns.
2. Add a `ProcessingInput` from the preprocessing step's training output to the postprocessing step.
3. Add an explicit `--input-training-data` argument and load the intended training CSV. If output prefixes contain both root and dated copies, choose the current root artifact or deterministically resolve the intended run; do not pick an arbitrary recursive match.
4. Pass the loaded frame into the pure validation/metric function.
5. Add a pipeline contract test that asserts both the argument and the output-to-input edge are present.

## Model Registry projection and units

- Publish each UI-facing quality metric as a top-level numeric scalar. Registry clients that project only top-level scalars will omit values left only inside nested validation JSON.
- Represent percentages as fractions in `[0, 1]`; do not multiply by 100. Validate all overall and per-category values at the registration boundary.
- Use names that match the revised semantics, such as `outlier_prediction_score` or `outlier_prediction_score__<category>`, rather than retaining a `_count` name for a rate.
- Keep raw row counts, thresholds, samples, and per-category diagnostics in the detailed validation JSON if they are useful for investigation, but do not register those counts as percentage scores.
- Be explicit about direction: a zero-prediction fraction and an outlier fraction are typically lower-is-better; a monotonic-constraint pass fraction is higher-is-better.

## Offline regression coverage

Cover at least:

- A small training fixture with hand-computable per-category quartiles and inference values exactly inside and outside the Tukey fences.
- Overall and per-category rates computed from inference row counts, including categories with no outliers.
- Missing training baseline behavior.
- Every published score is either null when mathematically undefined or a finite fraction in `[0, 1]`.
- Registration promotes the normalized scalar fields (including per-category rates) while preserving the detailed JSON.
- Pipeline definition connects the training output to the postprocessing input.

Run focused tests, the full test suite, Ruff, type checking, compile checks, and `git diff --check`. Local pipeline tests do not verify that an updated definition was published; if the user requests deployment, upsert, read back the definition, and only then start a separate execution.