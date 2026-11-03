---
name: api-contracts-kafka-polaris
description: "Use when authoring Kafka/Polaris event stream contracts."
version: 1.0
author: Grace (ML Engineering)
license: MIT
tags: [api-contract, kafka, polaris, event-driven, schema, documentation]
---

# API Contracts for Kafka/Polaris Event Streams

Use when writing an API contract that bridges a data producer (e.g., SageMaker) to a consumer service (e.g., user service) via Polaris (HTTP-wrapped Kafka).

## Trigger

- Documenting data flow between two teams (producer/consumer) over Polaris
- Defining segment/event payload schema for Kafka topics
- Establishing idempotency, ordering, and retry guarantees
- Creating a shared source-of-truth for both publisher and consumer implementation

## Scope

This skill covers:
- Publisher contract (HTTP endpoint, headers, request/response semantics)
- Subscriber contract (Polaris subscription config, webhook callback)
- Payload schema (root level, array items, nested objects)
- Idempotency strategy (sync_id UUID, deduplication at consumer)
- Message ordering guarantee (partition key selection)
- Retry policies (both sides)
- Error scenarios and recovery (DLT, manual replay)
- Monitoring/observability (NR dashboards, key metrics)
- Sample payloads (single, bulk, edge cases)
- Segment/event type catalogs (all valid keys, groups, categories)

## Workflow

### Step 1: Gather Requirements
- [ ] Who is the producer? (SageMaker, scheduler, API, etc.)
- [ ] Who is the consumer? (user service, coupon engine, etc.)
- [ ] What is the data? (segments, events, state mutations, etc.)
- [ ] How often? (batch daily, streaming, ad-hoc)
- [ ] What categories/types exist? (segment groups, event types, etc.)
- [ ] **Get the consumer team's PREFERRED PAYLOAD FORMAT first** (critical — see pitfalls)

### Step 2: Define Publisher Contract
- HTTP endpoint: `POST http://polaris.{region}.svc.cluster.local/event/{topic-name}`
- Headers:
  - `X-Publisher-Id`: Your app name (e.g., `sherlock`)
  - `X-Partition-Id`: **Critical**: Entity key for ordering (e.g., `userId`, `itemId`)
  - `Content-Type`: `application/json`
- Request body: Use the consumer's preferred schema
- Response contract:
  - 200: `Status:IN_OK` — message accepted
  - 4xx: `Status:IN_ERROR_CLIENT` — do not retry
  - 5xx: `Status:IN_ERROR_SERVER` — exponential backoff
- Retry policy: 5 attempts, exponential backoff for 5xx (1s → 2s → 4s → 8s → 16s)

### Step 3: Define Subscriber Contract
- Register Polaris subscription at: `https://polaris.internal.apps.prd.{region}.horizontals.olx.org/admin/sub/connected`
- Subscription JSON template (see references/subscription-template.json):
  - `id`: Consumer group name (e.g., `cosmos-user-service`)
  - `name`: Topic name (must match publisher's X-Event or endpoint)
  - `callback`: Consumer webhook URL
  - `map`: Projection (usually `$.payload` to unwrap Polaris envelope)
  - `filter`: Optional filtering rule
  - `retries`: 5 (standard)
  - `retriesDelay`: 5000 ms
  - `requestTimeout`: 10000 ms (increase if consumer is slow)
  - `publishToDlt`: true (send failed messages to DLT for manual replay)

### Step 4: Design Payload Schema
- **Ask the consumer's format preference FIRST — do not design in isolation.**
- If replacing an existing contract, preserve it as an explicit v1 path and add v2 behind a deliberate version/config selector; do not silently change the meaning of an existing topic.
- If the requirement says one request per domain entity/event, treat that as a hard invariant. Do not add batching, chunking, or a multi-entity envelope for efficiency unless the consumer explicitly approves it.
- Document ALL fields:
  - Type (string, integer, array, object)
  - Required (yes/no)
  - Description
  - Example values
- If enumerations exist (segment types, categories, status values), create a full catalog (see Step 11).

### Step 5: Define Idempotency and Retry Strategy
- Choose idempotency at the correct version boundary. A legacy v1 batch `sync_id` does not automatically make a v2 one-event-per-request contract safe.
- For one-request-per-event v2 contracts, define the event identity and whether the consumer deduplicates by event key, provider message ID, or a producer-generated ID. Do not add a legacy root envelope field merely because it is familiar.
- Preserve retry semantics independently for each version. A failed request should retry the same payload; after exhaustion, checkpoint only that request and later unsent requests.
- Validate pending/replay data with an explicit contract-version discriminator or separate checkpoint namespace so v1 mutations cannot be replayed through v2.

### Step 6: Define Ordering Guarantee
- **Partition key:** Must match the entity whose updates must remain ordered (for segment-membership events this may be `segment_key`, not `user_id`; confirm with the consumer).
- Inspect the installed publisher/client signature before specifying an ordering-key argument or header; use only the provider-supported mechanism.
- One event per request does not itself guarantee ordering. Document the exact key, topic, producer behavior, and consumer FIFO assumptions.
- Add an offline fake-client test asserting the ordering key and exact request count when the client supports it.
- **Pitfall:** If the partition key is missing, random, or chosen for the wrong state owner, concurrent updates can be applied out of order.
### Step 7: Error Scenarios & Recovery
- Client error (400, 404): Non-retriable — fix request and replay
- Server error (500): Retriable — backoff automatically via Polaris
- Retry exhaustion: Message lands in DLT (`{topic}_{subscription_id}_DLQ`)
- Recovery: Fix root cause, replay from DLT manually or via script
- Document: Which errors are user-fixable vs ops-fixable

### Step 8: Monitoring Setup
- Link to New Relic dashboards (by region: AP-SouthEast-1, EU-West-1, etc.)
- Key metrics:
  - `Message Inbound` (drops → producer down or Kafka down)
  - `Message Delivery Time` (rising → consumer slow or retries)
  - `DLT Message Count` (rising → schema/data issues)
  - `Consumer Lag` (unbounded → Polaris bug or rebalance)
- Alerting thresholds: e.g., DLT > 10/min → wake on-call

### Step 9: Rollout Plan
- Sandbox (Week 1): Test with sample data
- Pilot (Week 2): 1% → 10% of real traffic
- GA (Week 3): 100%, monitoring active

### Step 10: Document Sample Payloads
- v1 compatibility payload, if an existing contract must remain supported
- v2 single-entity/event payload, with exactly one domain event per request when required
- Explicitly document that v2 has no batch-size parameter or multi-event envelope when one-request-per-event is a requirement
- Edge cases: no changes, all removals, duplicate IDs, conflicting add/remove, and retry replay
- Each should be copy-pasteable and runnable

### Step 11: Create Segment/Event Type Catalog
- If payload includes enumerated types (segment keys, event types, status values):
  - Create **full reference table** with all valid keys
  - Organize by group/category if applicable
  - Example: `{TYPE}_{CATEGORY}` (e.g., `LOST_USER_MOTOR_BEKAS`)
  - Add to references/ as dedicated file
- Consumer must validate against this catalog on inbound

## Pitfalls

1. **Asking consumer too late**: Design payload yourself → they reject it. Ask first; adopt their format.
2. **Partition key missing or wrong**: Data races (concurrent mutations for same entity). Must be entity ID in X-Partition-Id.
3. **No idempotency key**: Network retry or Polaris failover duplicates messages. Always include sync_id.
4. **Forgetting segment/type catalog**: Producer sends typo → 400 error. Consumer rejects. Unclear what's valid. Maintain authoritative table.
5. **Retry policy too aggressive**: Only backoff on 5xx; never retry 4xx (needs fix first).
6. **DLT disabled**: Failed messages silently lost. Always enable `publishToDlt: true`.
7. **Callback timeout too short**: Consumer slow (DB write) → hits 10s timeout → retried. Increase `requestTimeout`.
8. **Monitoring dashboard missing**: No alert when DLT fills. Reference actual NR dashboards; include thresholds.
9. **Payload mismatch**: Initial design ≠ consumer expectation. Ask first.
10. **Silent replacement of a live contract**: Keep the current behavior as v1 and make v2 selection explicit.
11. **Accidental batching**: If the consumer requires one event per request, assert request count and one-event payloads in tests; do not retain a generic batch abstraction in v2.

## Support Files & References

- **`references/contract-template.md`** — Full 14-section contract template to copy and adapt
- **`references/polaris-specific.md`** — Polaris endpoints, subscription config, troubleshooting, DLT recovery
- **`references/segment-catalog-guide.md`** — How to build and maintain authoritative segment/event catalogs

## Verification Checklist

After writing the contract:
- [ ] Producer team can read and understand payload format
- [ ] Consumer team can read subscription config and implement webhook
- [ ] Sample payloads are copy-pasteable and runnable
- [ ] All segment/event keys are in catalog (no typos)
- [ ] Partition key is documented (ordering guarantee explicit)
- [ ] Idempotency strategy is clear (key, deduplication method)
- [ ] Retry policies match Polaris defaults (5 retries, exponential backoff)
- [ ] Error scenarios include both retriable and non-retriable cases
- [ ] Monitoring links to actual NR dashboards (by region)
- [ ] Rollout plan is concrete (dates, percentages, milestones)
- [ ] Both teams have signed off

## Template Structure

See `references/contract-template.md`:

```
1. Overview (purpose, parties)
2. Architecture (diagram, flow)
3. Publisher Contract (endpoint, headers, request/response, retry)
4. Subscriber Contract (subscription config, webhook)
5. Payload Schema (all fields, types, examples)
6. Data Semantics (segment groups, idempotency, ordering)
7. Error Scenarios & Recovery
8. Monitoring & Observability
9. Example Flows (happy path, error path, bulk)
10. SLA & Guarantees
11. Rollout Plan
12. Contacts & Escalation
13. Appendix: Segment/Event Catalog
14. Sign-Off (checkboxes for both teams)
```

## Critical Lessons

1. **Ask consumer's payload format first** (Pitfall #1, #9). Do not design in isolation. Single biggest source of rework.
2. **Segment/type catalogs are mandatory.** Typos in keys are the most common runtime error (Pitfall #4).
3. **Partition key is non-negotiable.** Skip it → data races (Pitfall #2).
4. **DLT is your safety net.** Enable it; monitor it; replay from it (Pitfall #6).
5. **Rollout incrementally.** Sandbox → Pilot → GA prevents surprises at scale.
6. **Always document ordering guarantee** at the consumer. They must not parallelize mutations for the same entity.
7. **Version before migration.** Preserve v1 behavior, expose v2 explicitly, and isolate v1/v2 retry and checkpoint state.
8. **Request cardinality is part of the contract.** If v2 says one segment/event per request, verify exactly one request per event and reject batching as an optimization.
