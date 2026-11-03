# Hermes + OpenAI rate-limit diagnosis

## Evidence pattern

A Hermes installation may use an OpenAI-compatible route while exposing no supported global RPM/TPM token-bucket setting. Do not copy provider-specific or third-party configuration keys into `config.yaml` merely because an article shows them: run `hermes config get`, inspect the installed config defaults/source, and check whether the command reports the key as recognized. Unsupported keys may be persisted but ignored.

## Safe mitigation sequence

1. Confirm the resolved route with `hermes config show`: provider, base URL, model, and output-token budget.
2. Confirm the account's current limits in the OpenAI organization/project limits page. Do not assume a generic Tier 1 RPM/TPM pair; limits vary by model, project, and organization.
3. Reduce `model.max_tokens` only when the workload can tolerate a smaller maximum response. OpenAI documents that the configured maximum output budget can affect rate-limit accounting.
4. Set `delegation.max_concurrent_children: 1` when delegated fan-out is creating bursts.
5. Use supported auxiliary-task concurrency settings only if the installed Hermes version recognizes them; documentation and installed versions can differ.
6. Validate with `hermes config check`, then start a new Hermes process so the process reloads configuration.
7. If 429s persist, inspect response rate-limit headers and usage rather than adding guessed retry/throttle keys.

## What this does and does not prove

- Lowering output budget and delegation concurrency mitigates bursts and token reservations.
- It does not impose a hard global RPM/TPM ceiling on the primary interactive loop.
- A hard ceiling requires a supported native Hermes limiter or an external OpenAI-compatible proxy/token-bucket layer; installing or designing either is a separate change.
- A successful config check verifies configuration/schema health, not OpenAI account-level rate-limit compliance.

## References

- OpenAI rate limits: https://platform.openai.com/docs/guides/rate-limits
- Hermes configuration: https://hermes-agent.nousresearch.com/docs/user-guide/configuration
- Hermes fallback providers: https://hermes-agent.nousresearch.com/docs/user-guide/features/fallback-providers
- Example third-party article to validate rather than trust blindly: https://lumadock.com/tutorials/hermes-agent-429-rate-limit-fix
