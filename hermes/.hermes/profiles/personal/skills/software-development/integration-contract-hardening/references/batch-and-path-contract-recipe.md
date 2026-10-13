# Batch and Path Contract Recipe

This reference records the focused offline recipe that motivated the umbrella skill. It is intentionally concrete enough to reproduce, but keeps repository-specific names out of the reusable workflow.

## Fake model seam

Use a fake with the narrow production method, for example:

```python
class FakeLLM:
    def __init__(self, response):
        self.response = response

    def get_response(self, user_input, conversation_id=None):
        return json.dumps(self.response), None
```

Feed the real processor a two-row DataFrame and exercise these responses:

- one result: expect a clear cardinality error mentioning expected 2 and got 1;
- three results: expect the corresponding oversized cardinality error;
- a JSON object instead of a list: expect a list/type error;
- a list containing a string or other non-object: expect an indexed result-shape error;
- two valid objects: assert both output rows remain present and aligned.

The cardinality guard must run before positional `zip()`/assignment; otherwise short responses silently lose rows and oversized responses silently discard extras.

## Filename safety matrix

For each user-controlled filename parameter, test both classes of unsafe input:

| Class | Example | Expected |
|---|---|---|
| Traversal | `../escape.csv` or `nested/../../escape.csv` | reject with `ValueError` |
| Absolute | `/tmp/escape.csv` | reject with `ValueError` |

Also retain a positive nested-relative case such as `nested/date/reviews.csv` discovered below an approved input root. Explicit valid column/name overrides should continue to work.

## Default/override matrix

Create an input fixture using the producer's real output column (for example, `content`) and assert the no-argument classification path succeeds. Create a second fixture with a deliberately different column and pass it explicitly to prove the override remains supported. If a CLI forwards defaults into a runner, monkeypatch only the runner seam and assert the forwarded keyword rather than making a real model call.

## Provider migration recipe

When replacing an external model/provider, inspect the reference implementation for model name, generation settings, credential secret shape, request method, and response extraction before selecting an SDK.

The inspected `code/sentiment-analyzer/` implementation used the legacy `google-generativeai` SDK, `gemini-2.5-flash`, `temperature=0.1`, and an AWS Secrets Manager secret named `gemini_api`, accepting `api_key` or `gemini_api` in the JSON payload. The target repository's `scarlet-mlops` protobuf constraint made that legacy SDK unsatisfiable, so the compatible adaptation used `google-genai`: lazy `genai.Client(api_key=...)` plus `client.models.generate_content(model=..., contents=..., config=...)`. Do not force incompatible protobuf pins; resolve and verify the lockfile.

Keep the classifier-facing seam unchanged: `get_response(text, conversation_id=...)` returns `(response.text, None)`. Combine system prompt and batch text when the provider lacks a separate system-message API. Keep SDK imports, secret retrieval, client construction, and network calls lazy; inject a model factory and secret loader for focused tests. Prefer environment-injected non-secret settings (`GEMINI_MODEL_NAME`, `GEMINI_SECRET_NAME`, `GEMINI_SECRET_REGION`) and never expose API-key values.

For a narrow smoke probe, use `tempfile.NamedTemporaryFile(prefix="hermes-verify-", suffix=".py", dir="/tmp")`, inject fakes, require a unique `AD_HOC_*: PASS` marker, and remove the file in `finally`. Report this as ad-hoc verification, never as canonical suite success, and do not perform live Gemini/AWS/SageMaker execution without authorization.

