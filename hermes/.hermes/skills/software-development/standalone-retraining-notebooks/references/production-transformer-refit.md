# Production transformer refitting in standalone notebooks

Use this reference when a standalone retraining notebook must reproduce the production transformer refit while avoiding direct calls to the retraining pipeline task.

## Required behavior

- Inspect `pipelines/retraining/tasks/refit_transformers.py` and the canonical vocabulary module before implementing a notebook-local equivalent.
- Fit only on the training partition. Validation and test rows must be transformed with the already-fitted objects.
- Use `ColumnTransformer` and production-compatible transformer components rather than custom numeric dictionaries.
- Resolve the canonical vocabulary from `gandalf.transformers.category_vocabularies`; do not infer L2 categories from the seven-day sample. Assert the expected cardinality (currently 75) and preserve the declared order.
- Normalize both current ad L2 values and historical category sequences with the production `normalize_category` mapping before encoding.
- Construct L2 encoders with `OneHotEncoder(categories=[L2_CATEGORIES], handle_unknown="ignore")`. This preserves fixed feature width and safely maps unknown values to zero vectors.
- Export the fitted encoder state, not only constructor parameters. At minimum preserve `categories_`, `_infrequent_enabled`, `drop_idx_`, `_drop_idx_after_grouping`, and `_n_features_outs` in the JSON `fitted_attrs` block.

## Handoff compatibility check

A JSON file that merely contains `categories` is not a fitted production artifact. Before claiming inference compatibility:

1. Serialize the transformer JSON.
2. Reconstruct it with `gandalf.transformers.utils.load_column_transformer_from_json` (or the exact production loader).
3. Transform a held-out DataFrame with both the in-memory fitted transformer and the reconstructed transformer.
4. Assert identical row counts, feature widths, finite values, and numerically equal outputs.

The loader has a finite transformer registry. If the notebook emits a component such as `StandardScaler` that the production JSON loader does not support, either replace it with the production-supported component or do not present the JSON as an inference-ready handoff. Add a focused regression test for every component type included in the artifact.

## Notebook import/order pitfall

If the notebook is opened from `experiments/`, resolve and insert the repository root into `sys.path` before importing repository modules such as `gandalf.transformers.category_vocabularies`. Keep this bootstrap behavior covered by the disabled-execution smoke test.

## Evidence boundary

Static contract tests prove that the notebook contains the intended URIs, vocabulary, stages, and safety flags. They do not prove that S3 inputs were available, transformers were fitted, training ran, or ONNX inference succeeded. Report those as separate evidence levels.