# Copilot and Long-Context Discrepancies

## Evidence pattern

A Hermes session can show all of the following at once:

- configured model: `gpt-5.6-luna`
- configured provider: `copilot`
- endpoint: `https://api.githubcopilot.com`
- no explicit `model.context_length` override
- local/general model metadata reporting about `1.05M` total context, with approximately `922K` input and `128K` output
- UI/session display showing `200K`

These values are not automatically contradictory. The first four describe the active route/configuration; the registry value describes a model/provider record; the display describes the client-resolved effective value.

## Investigation recipe

1. Inspect resolved config with the framework's config command; do not infer the provider from the model name.
2. Check whether `model.context_length` is explicitly set. If absent, the resolver is choosing metadata.
3. Inspect provider-specific model metadata and generic registry metadata separately.
4. Search the resolver's precedence rules to determine whether live provider metadata, endpoint-scoped cache, or a persistent cache wins.
5. Attempt a safe authenticated metadata request or minimal boundary probe against the active endpoint. Do not print credentials or full response bodies containing tokens.
6. If the live probe is unavailable, report the 200K route cap as unconfirmed and list stale metadata/client resolution as competing hypotheses.
7. Do not force `1_050_000` until the active endpoint accepts a request at that scale; otherwise the override can cause context-overflow errors.
8. After a provider/config change, reset or start a new session so the context estimate and prompt-cache prefix are rebuilt consistently.

## Important interpretation

`max_tokens: 32768` limits generated output and is independent of the context window. Compression thresholds determine when Hermes compacts history; they do not establish the provider's hard maximum. A 200K display can therefore be a provider-route limit, a client safety limit, or stale/incorrect metadata resolution; it is not proof that the underlying model has only 200K native capacity.

## Reporting language

Prefer:

> The direct/provider registry reports about 1.05M, while this session uses the Copilot route and Hermes currently resolves/displays 200K. The route's enforcement is [confirmed/unconfirmed]. The model's native capability and the active route's usable capability are separate.

Avoid claiming that Copilot definitely enforces 200K if no live request or authoritative provider response established that fact.
