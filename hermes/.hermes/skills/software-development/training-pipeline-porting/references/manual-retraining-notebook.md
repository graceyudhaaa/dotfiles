# Manual retraining notebook reference

Use this checklist when creating a notebook to investigate an ML retraining path against STG data.

## Required order

1. Load and display the STG configuration without exposing secrets.
2. Define bounded, safe controls (`RUN_REFIT=False`, `RUN_TRAINING=False`, one-batch smoke-test limits).
3. Refitting cell: call the production refit implementation using the STG manifest and base transformer artifacts.
4. Write refit outputs to a local, clearly named directory; do not publish them automatically.
5. Set transformer paths to the refit outputs, not the original artifacts.
6. Build datasets/loaders and inspect feature dimensions from a real batch.
7. Only after inspection, optionally run bounded training and inference comparison.

## Data-quality guards

- Log row/chunk counts and the number of usable values before each scaler fit.
- Treat missing previous history as a valid zero-feature case, but fit a scaler on an explicit zero baseline when the fitting library rejects an empty array.
- Normalize both legacy Feature Store slugs and current display names before category lookup.
- Use one exact unknown token (`Unknown`) across the normalization map, category map, and serialized transformer parameters.

## Subtle Python failure mode

Avoid `mapping.get(key, mapping["Unknown"])` when the fallback expression may be absent or otherwise unsafe. Python evaluates function arguments eagerly, so the fallback is evaluated even when `key` exists. Use an explicit lookup and fallback instead:

```python
index = mapping.get(key)
if index is None:
    index = mapping["Unknown"]
```

A broad `except` around this code can silently turn the resulting data into an empty array and make the later scaler failure misleading. Catch only expected conversion/lookup errors and log or count skipped values.

## Verification/reporting

Run the focused regression tests and lint/compile checks before any STG read. If the full suite has an unrelated failure, report it separately. Do not claim the notebook ran end-to-end without real STG execution output. AWS credentials being configured is not authorization to launch jobs or mutate artifacts; distinguish read-only inspection from training/publication and request explicit readiness for external execution.
