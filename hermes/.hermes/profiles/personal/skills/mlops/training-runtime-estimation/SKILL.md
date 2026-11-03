---
name: training-runtime-estimation
description: Estimate ML training ETAs from manifests and progress logs.
---

# Training Runtime Estimation

Use when a user asks for ETA, per-epoch duration, or remaining runtime for an ML training job and provides a manifest, progress log, or batch timing.

## Workflow

1. Inspect the actual training entry point and manifest schema before calculating.
   - Identify the field that counts training examples (`num_of_rows`, record count, or equivalent).
   - Distinguish training-row counts from auxiliary counts such as unique ads, vocabulary size, embedding items, or metadata objects.
   - Confirm batch size, epoch count, worker settings, and any max-batch limit from runtime configuration or logs.
2. Determine the effective split and batching behavior.
   - If data is split by files/chunks, note that an aggregate row total only approximates the split unless per-chunk row counts are available.
   - For an approximately uniform split, calculate `ceil(split_fraction * total_rows / batch_size)`.
   - Prefer exact counts from the first split's files when chunk sizes are uneven.
3. Anchor the estimate to current progress.
   - If the log says epoch `e` and batch `b`, treat the logged batch as completed only when the timing line is emitted after the optimizer step; state the convention if it matters.
   - Remaining training batches are approximately `(epochs - e + 1) * train_batches_per_epoch - b`.
   - Add validation batches for each epoch that will still run, including the current epoch if validation has not started.
4. Use measured timings carefully.
   - Sum the timed stages only as a compute-rate estimate; explicitly identify omitted work such as data loading, feature transformation, unlogged loss computation, synchronization, validation, checkpointing, and startup/finalization.
   - Give an optimistic/lower-bound estimate and a practical range when omitted overhead is material.
   - Never present a subcomponent sum as wall-clock time without labeling the assumption.
5. Report both useful views when requested:
   - Per-epoch estimate: training plus validation, with training-only time separately.
   - Remaining ETA from current progress, not merely total runtime from job start.
6. Verify all arithmetic with a calculator/tool and show the inputs and formulas compactly enough for the user to audit.

## Key formulas

For total rows `R`, batch size `B`, training fraction `f_train`, validation fraction `f_val`:

```text
train_batches = ceil(f_train * R / B)
val_batches   = ceil(f_val * R / B)
remaining_train_batches = total_epochs * train_batches - current_batch
```

If the current epoch's validation has not run:

```text
remaining_validation_batches = total_epochs * val_batches
```

For a measured training batch time `t_train` and validation batch time `t_val`:

```text
ETA_seconds ≈ remaining_train_batches * t_train
             + remaining_validation_batches * t_val
```

If validation timing is unknown, provide a range rather than inventing one.

## Pitfalls

- Do not use `all_ads_count` or another auxiliary manifest field as training rows unless the training code demonstrably iterates that population.
- A current batch number greater than the batch count implied by a candidate total is a diagnostic contradiction; stop and identify the wrong field, split, or batch-size assumption.
- Chunk-count percentages are not row-count percentages when files have unequal sizes.
- A progress log such as `forward=..., cluster_update=..., tower_update=...` may omit substantial wall-clock work between log statements.
- “Pipeline ETA” may include preprocessing, embedding generation, training, model upload, and postprocessing; if only training logs are available, label the result as training-stage ETA.

## Verification checklist

- [ ] Manifest field is semantically the training population.
- [ ] Batch size and epoch count come from code/config/logs, not guesses.
- [ ] File/chunk split behavior is checked.
- [ ] Current progress is subtracted from total work.
- [ ] Validation and other per-epoch work are included or explicitly excluded.
- [ ] Arithmetic is tool-verified.
- [ ] Result is labeled optimistic vs practical and training-stage vs full-pipeline.

See `references/gandalf-retraining-estimate.md` for the concrete pattern encountered in the Gandalf retraining pipeline.
