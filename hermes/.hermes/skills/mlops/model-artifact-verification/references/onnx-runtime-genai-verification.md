# ONNX Runtime GenAI verification

Use this checklist when adding or reviewing an ONNX Runtime GenAI text-generation adapter.

## API contract

Verify the installed package, not only examples or mocks:

```python
import onnxruntime_genai as og
print(getattr(og, "__version__", "unknown"))
print([name for name in dir(og.GeneratorParams) if "search" in name.lower()])
```

For current `onnxruntime-genai` releases, generation options are configured with:

```python
params.set_search_options(max_length=..., temperature=..., top_p=..., top_k=...)
```

Do not assume a mutable `params.search` object exists. Model fakes should expose `set_search_options` so an incorrect adapter fails in tests.

## Token-budget contract

`max_length` is the total sequence length, including encoded prompt tokens. If the adapter exposes `max_new_tokens`, encode once and set:

```python
input_tokens = tokenizer.encode(prompt)
params.set_search_options(max_length=len(input_tokens) + max_new_tokens)
generator.append_tokens(input_tokens)
```

Add a regression test whose fake tokenizer returns a non-empty prompt token sequence and assert the sum, not just the configured output value.

## Output contract

`generator.get_sequence(0)` may contain the input prompt plus generated tokens. For an adapter that promises generated text only, accumulate `generator.get_next_tokens()` after each `generate_next_token()` call and decode that accumulated sequence. Add a fake where `get_sequence(0)` differs from `get_next_tokens()` so prompt echoing is detected.

## Resource-bounded smoke probe

For a local CPU smoke test of a multi-gigabyte quantized artifact, use a short prompt and small output budget. Bound thread/allocator overhead when needed:

```bash
export OMP_NUM_THREADS=1
export ORT_NUM_THREADS=1
export MALLOC_ARENA_MAX=1
```

Record elapsed time, peak RSS, and exit status. A passing mocked test or structural artifact check does not prove that the model can initialize and generate on the target host.
