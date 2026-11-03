# PRD-to-repository capability mapping

Use this workflow when asked what an existing repository must change to satisfy a PRD, epic, or acceptance criteria. It is an evidence exercise, not an implementation plan inferred from product prose alone.

## 1. Establish both baselines

- Resolve the canonical PRD and record its URL, page/version/date when available. Read the specific epic and acceptance criteria directly; do not rely on a copied note or a flattened export if table cells, links, or status labels matter.
- Establish the actual repository root, branch, HEAD, and working-tree status. The checkout is the source baseline, not a proxy for whatever is deployed.
- Resolve the scope: which repo owns model/data logic, API/backend delivery, event tracking, and client/UI work. Do not assign non-repository work to a codebase simply because it contains the recommender.

## 2. Convert acceptance criteria into evidence rows

For each independently testable criterion, record:

| PRD requirement | Existing evidence | Status | Gap / next action | Owner boundary |
| --- | --- | --- | --- | --- |

Use statuses such as **implemented in source**, **partial**, **missing in this repo**, or **unverified externally**. Cite exact file paths and relevant symbols/configuration; include line numbers when available. Do not call something implemented merely because a field or dependency exists somewhere in the tree.

Follow every reference to prioritization rules, tracking contracts, and designs that affects acceptance. Preserve explicit TBDs as open dependencies rather than inventing values.

## 3. Trace recommendation signals through every layer

For behavior-driven recommendations, assess each signal independently across this chain:

1. event emitted and ingested;
2. persisted in the feature/event store;
3. extracted by the inference query/window;
4. transformed and actually consumed by the current model or ranking logic;
5. used to produce the required candidate set and exclusions;
6. refreshed on the required trigger/latency;
7. made available through a stable serving contract;
8. rendered and tracked by each required client.

A feature column being extracted is not proof that the model consumes it. A model generating a feed is not proof it is available to an interactive search-page request. A scheduled batch pipeline does not satisfy a dynamic-on-event criterion unless its measured freshness/trigger contract meets the requirement.

For SageMaker recommender repositories, inspect the inference entrypoint, user/ad feature-store retrieval, transformer artifact contract, ranking/query builder, output persistence, any MoEngage/client adapter, and pipeline schedule. Search for API/endpoint definitions and mobile/PWA integration evidence instead of assuming those layers exist.

## 4. Separate in-repo work from cross-system deliverables

Report concrete code gaps separately from integration/product work. Typical boundaries include:

- data science: signals/features, candidate/ranking logic, eligibility and fallback;
- platform/backend: online serving endpoint, cache/invalidation, event-triggered refresh, access and response schema;
- client teams: card layout, title, tap-through/deep link, platform parity;
- analytics/product: event/UTM parameters, attribution definitions, conversion measures.

An explicit missing endpoint or absent client code in the inspected repository means **not evidenced in this repo**, not that the organization has no implementation elsewhere. Identify the needed owner/system confirmation.

## 5. State evidence limits in the answer

- Distinguish static source/configuration evidence from current cloud deployment, live schedule state, model artifact contents, and production behavior. Verify those externally only when authorized and tools/context support it.
- State the branch and HEAD used. If the checkout is a feature/hotfix branch, avoid presenting it as the canonical production implementation without comparing the deployment branch/artifact.
- Give a prioritized answer: what can be reused, what must change in this repository, what must be built/contracted elsewhere, and unresolved decisions.
- Prefer a compact table plus a short practical sequence. Keep implementation ownership and acceptance criteria explicit; do not silently turn the whole PRD into a Gandalf-only task list.
