# Local ONNX Dataset Comparison

Use this procedure when comparing a local quantized ONNX Runtime GenAI model with an existing classified review export.

## Reproducible comparison contract

- Run the application's real processor path and production prompt. A model-only prompt does not exercise prompt formatting, batching, JSON parsing, index alignment, or post-processing.
- Record the exact artifact directory, backend, prompt source, model settings, fixture/reference files, and runtime environment.
- Align keyed rows by `(source, review_id)`. For exports without IDs, use exact content matching and label the weaker identity guarantee. Detect overlapping snapshots and conflicting reference classifications instead of silently deduplicating.
- Start with a small keyed sample, then increase batch size cautiously. A larger batch may produce incomplete or malformed JSON even when a smaller batch succeeds. Count malformed-output events separately from semantic mismatches; failed batches are not mismatches.
- Report exact combined matches plus sentiment-only and category-only matches. Preserve both values for every mismatch.

## Resource and timing evidence

Record CPU model, physical/logical core counts, RAM, swap, artifact size, thread/allocator environment variables, per-batch elapsed time, total elapsed time, peak RSS, exit status, and whether the model was real or fake. Persist results after each successful batch so a long comparison can resume without trusting truncated terminal output.

## Validated Phi-4 example

For the playstore-review project, Phi-4 CPU/int4 inference succeeded on the first five rows when using five-row batches and the production `ReviewProcessor` prompt. A ten-row batch returned malformed JSON, demonstrating why batch-size escalation must be measured rather than assumed safe. The local model can therefore be operational while still failing the application's structured-output contract at larger batches.
