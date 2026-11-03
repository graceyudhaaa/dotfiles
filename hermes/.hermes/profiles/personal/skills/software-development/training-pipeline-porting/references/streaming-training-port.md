# Streaming PyTorch/SageMaker Port Reference

## Validated port pattern

1. Copy/adapt the source tower, classifier, loss, and trainer modules into the target package.
2. Add package exports and replace old namespace imports with target-relative imports.
3. Keep the target's existing artifact/transformer and S3 dataset path unchanged.
4. Build `DataLoader(..., batch_size=None)` around the streaming dataset and create train/validation loaders.
5. Infer feature dimensions from the first real batch; fail clearly if the stream is empty.
6. Use a replayable limiter for smoke tests (`TRAIN_MAX_BATCHES`) instead of modifying the dataset.
7. Train one CPU epoch with a custom iterable that deliberately has no `len()`.
8. Save all model state dictionaries and architecture metadata under `SM_MODEL_DIR`.

## Important runtime fixes

- A streaming loader may not implement `__len__`; average losses using a counter incremented inside the loop.
- `tqdm.notebook` can import in a headless container and fail when iterated. Use `from tqdm import tqdm` for SageMaker CLI jobs.
- Construct AMP scalers with `enabled=device.type == "cuda"`; do not assume CUDA on the estimator.
- If the classifier optimizer steps before the tower loss backward pass, detach the classifier assignment probabilities used by the tower loss. Otherwise autograd can report that a variable needed for backward was modified in-place.
- Only set `persistent_workers=True` when `num_workers > 0`.
- `pin_memory` is useful for CUDA transfers and should be false on CPU runs.
- Put runtime packages in the requirements file copied to the SageMaker `source_dir`; project-only dependency groups are not necessarily installed by the training container.

## Verification commands

Use the target environment's package runner where possible:

```bash
uv run python -m compileall -q gandalf train_entrypoint.py
uv run --extra dev pytest -q tests/<focused-training-test>.py
uv lock --check
```

Then run an ad-hoc script that parses changed files and performs a one-epoch CPU optimizer step using a no-`len()` stream. Keep that script under a safe `/tmp/hermes-verify-*` path and remove it after execution. Report this separately from the full suite.

## Reporting boundary

A synthetic CPU smoke test verifies model/trainer wiring only. It does not verify S3 credentials, manifest contents, SageMaker input channels, estimator image compatibility, or a remote training job. State those boundaries explicitly.
