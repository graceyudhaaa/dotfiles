# Gandalf retraining ETA reference

## Observed pipeline semantics

The Gandalf training entry point reads `manifest["chunks"]`, splits the chunk list by position into 80% training, 10% validation, and 10% test, and streams each Parquet chunk in batches. The default training configuration in `gandalf/train.py` is `TRAIN_BATCH_SIZE=2560` and `TRAIN_EPOCHS=25`; environment variables can override both. The trainer runs validation after every training epoch.

The manifest can contain both:

- `num_of_rows`: total user-data rows retrieved across chunks; this is the relevant aggregate for estimating training rows.
- `all_ads_count`: unique ads used by the separate ad-embedding generation step; this is not the training-row count.

Because the split is by chunk rather than by rows, use `ceil(0.8 * num_of_rows / 2560)` only as an approximate training batch count unless row counts for the first 80% of chunks are available.

## Worked estimate pattern

For `num_of_rows=46,014,365`, batch size 2,560, and 25 epochs:

```text
approx training batches/epoch = ceil(0.8 * 46,014,365 / 2,560) = 14,380
approx validation batches/epoch = ceil(0.1 * 46,014,365 / 2,560) = 1,798
```

At log position `epoch 1/25, batch 827`, if that timing line represents a completed batch:

```text
remaining training batches = 25 * 14,380 - 827 = 358,673
```

The log `forward=0.2s, cluster_update=0.2s, tower_update=0.6s` sums to 1.0 second of timed training compute. This yields about 99.6 hours of training compute remaining. If validation takes 0.2–1.0 seconds per batch, add about 2.5–12.5 hours across 25 validations. A useful training-stage estimate is therefore approximately 4.3–4.7 days remaining, before unlogged I/O and other pipeline stages.

For one epoch, the same assumptions yield approximately 4.0 hours of training and 4.1–4.5 hours including validation.

## Important qualification

The timed components are not necessarily wall-clock batch duration. The trainer also loads and transforms batches, computes alignment/compactness losses, and performs framework overhead between the logged stages. Present the result as an optimistic compute-based estimate plus a practical range, and call it a training-stage ETA unless preprocessing, embedding generation, upload, and postprocessing timings are also known.
