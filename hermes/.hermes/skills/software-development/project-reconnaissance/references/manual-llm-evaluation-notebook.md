# Manual LLM evaluation notebook checklist

Use this reference when adding a notebook to exercise an existing repository LLM adapter and classifier without changing production code.

## Adapter-first workflow

1. Inspect the adapter constructor, required environment variables, request payload shape, prompt resolver, and response contract before writing notebook cells.
2. Instantiate the real adapter and inject it into the production processor; do not duplicate batching, parsing, retry, or alignment logic in the notebook.
3. Keep model configurations explicit and JSON-compatible. For Bedrock Converse adapters, use the adapter's expected `model_id`, `messages`, `system`, and `inferenceConfig` keys rather than calling boto3 directly.
4. Support a list of model configurations for comparison, but default to one known model ID and make additional IDs user-editable rather than assuming regional availability.

## Safety and execution modes

- Set `ENV` and the provider region before importing configuration or requesting a response when the adapter reads them at runtime.
- Default real inference, publishing, deployment, pipeline start, and external writes to disabled. Use an obvious `RUN_INFERENCE = False` or equivalent cell-level gate.
- Use a small deterministic fixture by default and accept an optional local input file through a configurable path. Fail clearly when a supplied file lacks the expected text column.
- Keep optional exports local and explicit; never write model outputs to S3, Redshift, or a deployment artifact path from an evaluation notebook.
- Label offline payload checks separately from live provider execution. A successful payload construction does not prove model access, credentials, quotas, network reachability, or output quality.

## Verification contract

- Add an offline adapter-payload assertion before the live cell, checking the selected model ID and critical generation settings.
- Run the live path through the current production processor so indexed inputs, JSON parsing, missing-result retries, and output alignment are exercised.
- Validate notebook JSON and parse every code cell with `ast` after removing IPython magic lines. If a notebook runner is unavailable, execute cells sequentially in a controlled namespace as supplemental verification and report that distinction.
- Keep the notebook interpretation narrow: it can demonstrate integration and response-contract compatibility, not classification quality or production readiness. Quality comparison requires labeled data and separate metrics.

## Common pitfalls

- Do not confuse a model ID accepted by the SDK with one enabled in the selected AWS region/account; keep availability checks and live execution explicit.
- Do not bypass the production processor by writing a second prompt loop; doing so makes the notebook unable to detect regressions in the current code path.
- Do not claim live model results when the notebook was only syntax-checked or run with inference disabled.
- Do not add provider credentials, tokens, or secret values to notebook cells or outputs.
