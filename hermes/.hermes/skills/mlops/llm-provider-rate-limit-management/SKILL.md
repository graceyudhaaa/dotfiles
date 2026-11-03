---
name: llm-provider-rate-limit-management
description: "Use when diagnosing or mitigating LLM provider rate limits."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [llm, rate-limits, rpm, tpm, 429, providers, agents]
    related_skills: [llm-runtime-capability-diagnosis, hermes-agent, systematic-debugging]
---

# LLM Provider Rate-Limit Management

## When to use

Use when an agent or LLM integration receives HTTP 429 responses, exhibits retry bursts, exceeds provider RPM/TPM limits, or needs a safe throughput configuration for a named provider tier.

## Operating principles

1. Treat rate limits as route-, account-, project-, model-, and metric-specific. Do not assume a generic Tier 1 RPM/TPM pair is current or applies to the active model.
2. Resolve the actual provider, endpoint, API mode, credential/account scope, model, output-token budget, auxiliary routes, and concurrency paths before changing configuration.
3. Separate reactive retry/backoff from proactive throttling. A retry delay handles a failed request; a queue/token bucket prevents the request from being sent too early.
4. Prefer supported, provider-native or application-native settings. Never add guessed configuration keys based solely on a third-party article; verify recognition and runtime use in the installed version.
5. Keep token budgets distinct from context windows. A high `max_tokens` value can affect provider rate accounting even though it is not the model context size.

## Investigation workflow

### 1. Establish authoritative limits

Check the provider's authenticated organization/project limits page or API response headers for the exact route and model. Record RPM, TPM, reset behavior, and scope. If account access is unavailable, label the limits as unverified instead of presenting a generic tier table as fact.

### 2. Inspect the effective agent route

Read resolved configuration and runtime output, including provider and base URL, model and alias expansion, API protocol/mode, output-token budget, delegation and gateway concurrency, auxiliary model calls, configured retries, fallbacks, and credential pools.

### 3. Choose the least invasive mitigation

Use this order:

- reduce output-token reservation when response length permits;
- serialize or cap delegated/auxiliary fan-out when bursts are the cause;
- configure a supported proactive RPM/TPM limiter or queue if the runtime provides one;
- otherwise place a verified external token-bucket/proxy layer in front of the provider;
- retain exponential backoff and `Retry-After` handling as a safety net.

Concurrency control alone is not a hard RPM/TPM guarantee for a sequential agent loop. It reduces bursts but does not enforce a per-minute budget.

### 4. Apply and verify configuration

Use the application's supported configuration command rather than hand-editing its YAML. Check whether each key is recognized, run the application's config validation, and start a new process if settings are loaded only at startup. A successful config validation proves syntax/schema health, not provider-limit compliance.

### 5. Validate behavior

Use a bounded smoke or load test appropriate to the environment. Inspect 429 counts, `Retry-After`, remaining-limit headers, token usage, retry count, queue latency, and completion success. Keep live account tests separate from offline config checks.

## Hermes-specific guidance

For Hermes, load the protected `hermes-agent` skill and current official documentation before selecting keys. Use `hermes config show`, `hermes config get KEY`, `hermes config set KEY VALUE`, and `hermes config check`. For delegated burst control, `delegation.max_concurrent_children` is a supported setting. `model.max_tokens` can bound output reservation, but lowering it may truncate long responses. Do not assume third-party keys such as `rate_limit_rpm`, `rate_limit_tpm`, or retry names are supported; an unrecognized key can be saved without being consumed by the running agent.

If no verified global primary-agent limiter exists in the installed Hermes version, report that explicitly and distinguish burst mitigation from a hard provider ceiling. Do not claim OpenAI Tier 1 compliance without checking the account's current organization/project/model limits.

See `references/hermes-openai-rate-limit-diagnosis.md` for the reusable Hermes/OpenAI evidence pattern and references.

## Common pitfalls

- Copying a third-party config snippet without checking the installed application's schema and source.
- Assuming OpenAI Tier 1 always means one fixed RPM/TPM pair.
- Treating retries as proactive throttling.
- Treating concurrency one as a per-minute rate limit.
- Forgetting auxiliary, delegated, gateway, or cron calls that share provider quota.
- Reducing `max_tokens` without documenting the response-length trade-off.
- Calling a config check or successful smoke test proof of account-level compliance.
- Changing provider/model/tool configuration in the middle of a cached conversation instead of restarting/resetting as required.

## Reporting standard

Report active route first, then limits and evidence class:

- **confirmed** — observed in active config, authenticated metadata, response headers, or measured test;
- **reported** — supplied by provider docs or a third-party source but not exercised on the active route;
- **unverified** — account or runtime evidence was unavailable.

Always state what was changed, what was not changed, verification scope, and whether the mitigation is a hard ceiling or only burst reduction.
