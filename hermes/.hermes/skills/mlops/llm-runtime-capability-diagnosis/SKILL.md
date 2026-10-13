---
name: llm-runtime-capability-diagnosis
description: "Diagnose model route, throughput, and capability mismatches."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [llm, context-window, model-metadata, providers, inference, troubleshooting]
    related_skills: [systematic-debugging, hermes-agent, serving-llms-vllm]
---

# LLM Runtime Capability Diagnosis

## When to use

Use when a model's displayed context window, output limit, tool capability, or cost differs from published metadata; when a provider appears to cap a model below its advertised limit; or when an agent UI shows a suspiciously small effective window.

## Core model

Do not treat "the model's context window" as one universal number. Resolve four layers:

1. **Model-native capability** — the model family on its canonical/direct API.
2. **Provider-route capability** — the selected provider, endpoint, account, plan, OAuth route, proxy, API mode, or regional deployment.
3. **Client/runtime capability** — agent-side safety limits, metadata resolver behavior, token budgeting, tool-schema overhead, or session constraints.
4. **Effective capability** — the smallest applicable limit, often with input and output limits that must fit within a total budget.

A registry value is evidence about a model, not proof that the active route accepts that value.

## Required investigation sequence

### 0. Check invocation eligibility before debugging payloads

A model can be valid while a specific model ID, throughput mode, account, or Region is not. When a runtime returns an error such as “on-demand throughput isn’t supported” or asks for an inference profile, treat that as a route/entitlement failure first—not as evidence of malformed prompts, batching, or response parsing.

Resolve these separately:

- workload/service Region (for example, the SageMaker processing Region)
- model-runtime client Region
- direct model ID versus geo/global/application inference-profile ID or ARN
- account model access and IAM permissions for the chosen route
- data-residency implications of cross-Region routing

Do not fix a Bedrock route failure by blindly changing the global AWS Region variable. A pipeline may use one Region for SageMaker, S3, Secrets Manager, and VPC settings while the model client needs another. Introduce a dedicated model-runtime Region setting and test it independently.

Use the provider’s current model page and the exact runtime exception as evidence. If a model is unavailable in the workload Region, choose one of these explicitly: a supported local model, a supported inference profile, or a separate model-runtime Region. Record the selected route and its data-transfer implications before deployment.

See `references/bedrock-model-route-diagnosis.md` for a concise Bedrock example and verification checklist.

### 1. Identify the actual route

Read the resolved configuration, not just the model name:

- model ID and alias expansion
- provider
- base URL/hostname
- API mode or protocol
- account/auth type when relevant
- explicit context-length override
- output `max_tokens`/`max_output_tokens`
- compression/compaction settings

A model alias may resolve to different routes in different sessions. The provider and endpoint are part of the model identity for capability diagnosis.

### 2. Separate the limits

Keep these fields distinct:

- total context window
- maximum input/prompt tokens
- maximum output tokens
- agent/client safety ceiling
- compression trigger threshold
- per-tool output truncation

An output setting such as `max_tokens: 32768` is not a 32K context window. Likewise, a compression threshold controls when history is compacted; it is not automatically a server hard cap.

### 3. Resolve metadata provider-aware

Use this evidence priority:

1. Authenticated live endpoint metadata or a minimal boundary probe against the active route.
2. Provider-specific model metadata for the exact provider and model ID.
3. A current general model registry.
4. Framework hardcoded family fallback.
5. Generic default fallback.

Compare sources rather than silently selecting the largest number. Provider `/models` metadata can itself be route-specific or incomplete, so record its provenance and timestamp.

### 4. Build a capability table

For each source, record:

| Source | Route/model | Input | Output | Total | Confirmed? |
|---|---|---:|---:|---:|---|
| Canonical model docs | ... | ... | ... | ... | ... |
| Active provider metadata | ... | ... | ... | ... | ... |
| Client resolver | ... | ... | ... | ... | ... |
| UI/session display | ... | ... | ... | ... | ... |

The table prevents a direct-API value from being mistaken for the active proxy/OAuth value.

### 5. Test before overriding

Before recommending a larger client-side override, verify that the active endpoint accepts it. A safe probe is preferable to a full agent run and should avoid exposing credentials. If the live probe cannot be completed, say the route limit is unverified and present the larger value only as a candidate.

Never recommend forcing a larger context solely because a generic registry says the model supports it. An incorrect override can turn safe compaction into repeated context-overflow requests.

### 6. Respect session and cache invariants

After changing model, provider, metadata, tools, or context configuration, reinitialize/reset the session as the client requires. Do not mutate the established prompt prefix or tool surface mid-conversation merely to change the context estimate; that can invalidate prompt caching and produce misleading usage readings.

## Reporting standard

Lead with the active route. Explain the difference between canonical and effective limits. Explicitly label each statement as:

- **confirmed** — observed in active config, live metadata, or a successful probe;
- **reported** — supplied by a registry/provider response but not independently exercised;
- **hypothesis** — plausible explanation for a discrepancy that still needs a probe.

Use wording such as:

> The model registry reports 1.05M on the direct route. This session uses provider X at endpoint Y, whose effective limit is displayed as 200K. The 200K route enforcement is confirmed/unconfirmed; it is not evidence that the model itself is only 200K.

## Common pitfalls

- Confusing provider limits with model limits.
- Treating stale cached metadata as current server behavior.
- Assuming an alias has the same capabilities across providers.
- Treating output-token budget as context size.
- Treating compression thresholds or tool-output truncation as hard model limits.
- Setting an explicit context override before checking the endpoint.
- Reporting a likely route cap as confirmed when the live probe timed out or was unavailable.
- Forgetting that a new session/reset may be required after a metadata or configuration change.

## Hermes integration

For Hermes-specific commands, configuration keys, and provider routing, load the protected `hermes-agent` skill and consult the official Hermes documentation. This skill supplies the cross-provider diagnostic method; it does not replace Hermes' current provider-specific reference.

## Supporting reference

See `references/copilot-and-long-context-discrepancies.md` for the concrete route-vs-model evidence pattern captured from a Hermes investigation.
