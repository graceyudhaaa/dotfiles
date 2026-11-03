# Local ONNX inference verification

Use this sequence for a local quantized-model probe:

1. Validate the exact artifact directory and required files before loading the runtime.
2. Run one real fixture row through the production processor and prompt with batch size 1. This tests prompt formatting, model output, JSON parsing, and result alignment together.
3. On a memory-constrained CPU host, begin with `OMP_NUM_THREADS=1`, `ORT_NUM_THREADS=1`, `MALLOC_ARENA_MAX=1`, and a small `max_new_tokens` value. Record elapsed time and peak RSS.
4. For Phi-4 ONNX Runtime GenAI, format the request with `<|system|>...<|end|><|user|>...<|end|><|assistant|>` markers.
5. Decode only newly generated tokens from `get_next_tokens()` after each generation step. Decoding the full sequence can echo the prompt and break JSON parsing.
6. Treat natural-language output as a failed integration when the application requires a JSON array. Preserve the raw response for diagnosis.

The validated playstore-review probe used `tests/fixtures/extracted_reviews/day-1.csv`, `ReviewProcessor(batch_size=1)`, `text_column="content"`, and `start_idx=0, end_idx=1`. It produced a parsed positive result with empty categories after the Phi-4 chat-format fix.