# Local ONNX inference verification

Validated probe pattern for a CPU int4 Phi-4 ONNX Runtime GenAI backend:

```bash
export PLAYSTORE_REVIEW_INFERENCE_BACKEND=phi4_onnx
export PLAYSTORE_REVIEW_PHI4_MODEL_DIR="$PWD/artifacts/phi-4-mini-instruct-onnx/cpu_and_mobile/cpu-int4-rtn-block-32-acc-level-4"
export PLAYSTORE_REVIEW_PHI4_MAX_NEW_TOKENS=256
export OMP_NUM_THREADS=1
export ORT_NUM_THREADS=1
export MALLOC_ARENA_MAX=1

uv run python -c '
from pathlib import Path
from playstore_review.prediction.predict import ReviewProcessor

processor = ReviewProcessor(batch_size=1)
results, _ = processor.predict(
    data=Path("tests/fixtures/extracted_reviews/day-1.csv"),
    text_column="content",
    start_idx=0,
    end_idx=1,
)
print(results.to_json(orient="records", force_ascii=False, indent=2))
'
```

This exercises the real fixture, production prompt, adapter, JSON parser, and result alignment. The validated first row produced positive sentiment with empty categories. On the constrained host it required roughly one minute and peaked around 5.2 GB RSS.

Failure interpretation:

- Exit 137 during model construction: runtime initialization exceeded available memory.
- Natural-language output followed by JSON parsing failure: generation ran, but prompt formatting or output conformance is wrong.
- Prompt text present in the decoded output: the adapter decoded the prompt-inclusive sequence instead of only newly generated tokens.
- Repeated or malformed output: verify the model-specific chat markers before changing sampling parameters.
