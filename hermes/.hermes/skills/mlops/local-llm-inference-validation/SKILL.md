---
name: local-llm-inference-validation
description: "Validate local LLM inference from artifact to output."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [llm, inference, onnx, local-models, validation, fixtures]
    related_skills: [llm-runtime-capability-diagnosis, model-artifact-verification, systematic-debugging]
---

# Local LLM Inference Validation

## When to use

Use when a repository introduces or troubleshoots a local LLM backend, especially a quantized ONNX Runtime GenAI model, and the goal is to prove that real application inputs produce output accepted by the application's parser and result-alignment logic.

## Validation gates

Treat these as separate gates:

1. **Artifact validity** — the exact model directory exists and contains the required runtime files.
2. **Runtime initialization** — the model and tokenizer load without an OOM or native runtime failure.
3. **Generation** — the model produces tokens within a bounded time and memory budget.
4. **Prompt compatibility** — the input uses the chat/instruction format expected by the model family.
5. **Output conformance** — the raw response satisfies the application's schema, JSON parsing, batching, and index-alignment contract.

A successful free-form response proves only generation; it does not prove application integration.

## Procedure

1. Inspect the artifact manifest, runtime API, adapter, production prompt, parser, and representative fixture schema before changing code.
2. Start with one real fixture row and the production processor path. Use batch size 1 and explicit row bounds. Do not start with the complete fixture set because it obscures memory, latency, and output failures.
3. On a constrained CPU host, begin with `OMP_NUM_THREADS=1`, `ORT_NUM_THREADS=1`, `MALLOC_ARENA_MAX=1`, and a small `max_new_tokens` budget. Measure wall time and peak RSS.
4. Capture the raw model response before parsing when the application contract fails. Classify the failure as prompt-format, generation, or output-schema failure.
5. For Phi-4 ONNX Runtime GenAI, use `<|system|>...<|end|><|user|>...<|end|><|assistant|>` markers. Do not assume that concatenating plain system and user text is equivalent.
6. Decode only generated tokens collected from `get_next_tokens()` after each generation step. Decoding a prompt-inclusive sequence can echo the input and make valid JSON unparsable.
7. Re-run the end-to-end fixture probe after each adapter or prompt change, then run focused unit tests and the canonical project suite.

## Test design

Keep deterministic fake-runtime tests for lazy loading, search options, prompt construction, generated-token decoding, and error handling. Keep real-model execution as a small explicit smoke test rather than a normal unit test. Assert the parsed application result, not merely that output is non-empty.

For batched classification, verify that every result has the required integer index, that indexes are neither missing nor duplicated, and that results align to the source rows. Preserve duplicate source review IDs when the domain permits them; identity validation belongs at the natural-key layer, not at a raw global-ID layer.

## Resource and reporting standard

Report the exact artifact path, fixture file, row range, batch size, prompt/backend selection, token budget, elapsed time, peak RSS, and exit status. Distinguish confirmed real execution from deterministic fake tests. Do not claim the full dataset was validated when only a one-row smoke test ran.

## Pitfalls

- Treating model load as proof that generation or application parsing works.
- Testing only a synthetic sentence instead of a real fixture row.
- Sending a chat-tuned model an unstructured concatenation of system and user text.
- Decoding the full generated sequence and accidentally including the prompt.
- Increasing output length or batch size before establishing a one-row baseline.
- Calling a natural-language response successful when the application requires a JSON array.
- Running the complete fixture corpus against a heavyweight model as the first probe.

## Supporting reference

See `references/local-onnx-inference-verification.md` for the validated Phi-4 CPU probe pattern and failure distinctions.
