---
name: api-contract-authoring
title: API Contract Authoring
trigger: Use when writing API contracts for service integrations.
description: Write production API contracts for HTTP/async integrations.
---

# API Contract Authoring

## Trigger

Use when writing, reviewing, or updating API contracts for HTTP/async integrations between services (SageMaker → Polaris, payment APIs, event streams, webhooks, etc.).

## Steps

### 1. Gather Inputs
- [ ] Identify publisher (data source) and consumer (downstream)
- [ ] Obtain reference spec from downstream team if available (critical: validate your design against their actual payload format, not assumptions)
- [ ] Locate an existing contract template in your organization (e.g., `/Works/Contracts/API Contract - [Catalyst] [DAPI] to User Service.md` or similar)
- [ ] Identify integration type: HTTP-only (publisher focus), full-stack (pub + broker + consumer), or event-driven (async)

### 2. Define Integration Layers

Determine which layers to document:

| Layer | Scope | When Include |
|-------|-------|-------------|
| **Publisher Contract** | Source → Broker (HTTP headers, payload, retry, partition key) | Always (primary focus) |
| **Broker Configuration** | Broker setup (topic, partitions, replication, retention) | If broker is managed/configurable |
| **Consumer Contract** | Broker → Destination (subscription, callback, deduplication) | If multiple consumers or async delivery |

**Recommendation**: Start with publisher contract only; add broker + consumer as cross-team coordination requires.

### 3. Build Publisher Contract Structure

Follow this outline (adapt to your template):

```
1. Overview & Architecture
   - Diagram (text or visual) showing data flow
   - Scope statement (what this contract covers)

2. HTTP Endpoint & Headers
   - Endpoint URL (production + region variants)
   - Required headers table (name, value, required, description)
   - Include: Content-Type, custom publisher/partition identifiers

3. Request Payload Schema
   - Example JSON payload (realistic, multi-user if batching)
   - Root-level fields table (name, type, required, description)
   - Nested object schemas (user, segment, event, etc.)
   - Constraints table (max batch size, max field lengths, formats)

4. Response Contract
   - Success response (2xx status, body, Polaris/broker action)
   - Client errors (4xx: non-retriable, examples)
   - Server errors (5xx: retriable, examples)
   - Error response body structure

5. Retry Strategy
   - Policy table (error code → retry? backoff? max attempts)
   - Backoff schedule (concrete times: 1s, 2s, 4s, 8s for exponential)
   - Idempotency mechanism (sync_id, UUID, dedup window)
   - Don't retry 4xx (permanent); DO retry 5xx and timeouts

6. Message Partitioning & Ordering
   - Partition key strategy (how messages are sharded)
   - Per-key FIFO guarantee (if applicable)
   - Example: X-Partition-Id header = userId → same partition → ordered

7. Payload & Metadata Semantics
   - Business meanings (what each field represents)
   - Valid value ranges, enums, formats
   - If domain-specific (segments, tiers, etc.), reference or list them

8. Example Flows
   - Happy path (successful publish)
   - Retry path (timeout → backoff → success)
   - Error path (schema validation failure → manual fix)

9. Monitoring & Observability
   - Metrics to export (counter: publishes, histogram: latency, gauge: retries)
   - Logging requirements (what to log: sync_id, status, attempt, duration)
   - Alerts (when to fire: retry exhaustion, 3+ failures)

10. Troubleshooting
    - Common issues (network, schema, partition, performance)
    - Root cause + fix for each

11. Deployment Checklist
    - Pre-launch verification items (endpoint configured, headers set, retry logic, monitoring)

12. Support & Escalation
    - Owner per component (publisher team, broker team, consumer team)
    - Slack channels, on-call rotations
```

### 4. Validate Against Downstream

**Critical step** — do NOT assume your payload design matches consumer expectations:

- [ ] Obtain reference contract or payload spec from consumer team
- [ ] Compare your `add_segments`, `data`, field names, nesting with their actual webhook/callback spec
- [ ] If mismatch: ask consumer first, then revise your contract (not the other way around)
- [ ] Test in staging with actual consumer code if possible
- [ ] Document any transformation Polaris/broker does (envelope wrapping, field extraction, projection)

### 4a. Handle contract migrations with multiple source artifacts

When an implementation is upgrading an existing payload rather than authoring a greenfield contract, separate three concerns before editing:

1. **Source normalization:** map each input artifact to canonical domain values. If the payload combines multiple datasets (for example, behavior and purchase history), define the join identity, missing-row behavior, null/zero semantics, and precedence explicitly.
2. **Domain semantics:** derive adds, removals, display names, and enum keys in a pure/testable layer. Keep human-facing labels separate from machine keys; if a business label contains characters rejected by the API grammar (such as an apostrophe), do not silently send the label as the key—record the required canonical key decision and preserve the label in the name field.
3. **Transport envelope:** add idempotency, batching, partitioning, retries, and response handling only after the normalized mutations are specified. The shared client should remain domain-agnostic.

Before implementation, compare every authoritative source available (consumer/WIP page, local contract, existing client tests, and sample artifacts). If they disagree, record a decision gate in the plan instead of choosing silently. In particular, do not invent a missing producer/query for a newly required dataset: identify the runtime artifact and owner first, then wire it through the pipeline.

For migrations, require an offline dry-run using representative fixtures from each source artifact. Validate the final JSON envelope and segment catalog without contacting the broker or writing to external systems. Derive catalog totals from the deduplicated authoritative key set and preserve only explicitly supported group/category combinations; do not assume a full cross-product. Compare the final key set with the source and test the resulting count.

### 4b. Offline request capture and batch inspection

When a user wants to inspect what an integration would send, create a real offline capture from the production payload-building path rather than hand-writing a representative example. Replace the network client/session with a capture seam or call only pure client formatting helpers; never contact the downstream service for a dry run.

Capture and label all of the following:

- HTTP method and fully resolved target URL, including topic
- Exact header names and values emitted by the client (preserve casing, such as `X-Publisher-id`)
- The complete envelope, including generated `sync_id` and `data`
- Batch number, batch size, total batch count, and aggregate add/remove counts
- An explicit `network_call_made: false` marker

For large payloads, persist the complete captured batch in a JSON artifact and include a concise summary in the accompanying documentation. Verify the artifact by parsing it and checking the expected header, envelope keys, and batch size. When reviewing nested records, inspect aggregate batch counts and search all records for removals/additions; do not infer that a whole batch has no `remove_segments` merely because the first visible record has an empty list. Document whether counts refer to mutation records, segment operations, or batches.

### 5. Create Companion Documents

**Publisher Contract** (main focus): 600+ lines covering all steps above

**Quick Reference**: One-pager with:
- cURL example
- Minimal payload template
- Response codes table
- Retry backoff schedule
- Valid enums (segments, categories, etc.)
- Common errors & fixes
- Python/Java implementation skeleton

**README** or integration guide:
- Who reads what (data team, ops, backend, product)
- Quick start (5-7 steps)
- Validation checklist (for sign-off)
- Links to other contracts

**Full Integration Contract** (if applicable):
- Publisher + Broker config + Consumer (webhook, DLT, deduplication)
- Include only if you own the full pipeline or cross-team coordination is needed

### 6. Segment/Enum Reference (if applicable)

If your contract involves domain-specific values (user segments, package types, categories):

- [ ] Create a complete reference table in an appendix or `references/` support file
- [ ] Format: `{TYPE}_{CATEGORY}` or similar (consistent uppercase/underscores)
- [ ] Total count (e.g., "66 keys: 22 types × 3 categories")
- [ ] Examples: `LOST_USER_MOTOR_BEKAS`, `HAS_PURCHASE_HL_MOBIL_BEKAS`
- [ ] Link from contract to reference (pointer in section 7)

### 7. Implementation & Code Examples

Include:

```python
# Retry logic (exponential backoff)
def publish_batch(payload, max_retries=5):
    for attempt in range(max_retries + 1):
        try:
            response = requests.post(url, json=payload, headers=headers, timeout=30)
            if response.status_code == 200:
                return True
            elif 400 <= response.status_code < 500:
                return False  # Don't retry 4xx
            else:
                raise Exception(f"5xx: {response.status_code}")
        except (Timeout, ConnectionError) as e:
            if attempt < max_retries:
                wait = 2 ** attempt
                sleep(wait)
            else:
                return False
```

- Retry only on 5xx and timeouts
- Don't retry 4xx
- Use exponential backoff (1s, 2s, 4s, 8s)
- Preserve sync_id/idempotency key across retries

### 8. Peer Review Checklist

Before finalizing:

- [ ] HTTP spec is complete (endpoint, all headers, all payloads, all responses)
- [ ] Retry strategy is explicit (which codes retry, which don't, backoff times)
- [ ] Partition/ordering strategy is clear (if applicable)
- [ ] Segment/enum reference is complete and validated
- [ ] Example flows cover happy path + 2+ error scenarios
- [ ] Code examples are runnable (not pseudocode)
- [ ] Monitoring metrics are actionable (not vague)
- [ ] Support contacts and escalation paths are assigned
- [ ] Deployment checklist is concrete (not aspirational)
- [ ] Downstream team has reviewed and signed off

---

## Pitfalls

1. **Assuming consumer format** — Do NOT design a payload and then ask if it works. Get the consumer spec first, then design to match. Common mistake: underspecifying field names, nesting, or enum values and discovering mismatch in staging.

2. **Ignoring retry exhaustion alerts** — Specify what to do when max retries are reached. Where do failed messages go? Dead Letter Topic? Logging? Alert? Without this, silent failures happen.

3. **Weak or invented partition key strategy** — If the authoritative consumer contract defines a partition key, document it explicitly (for example, `X-Partition-Id = userId`) and state the FIFO guarantee. If the authoritative spec omits partitioning, do not invent a required partition header or claim ordering; document ordering as unspecified and rely only on verified broker guarantees.

4. **Non-retriable vs. retriable confusion** — 4xx = client error (your fault, don't retry; fix and resend). 5xx = server error (transient, retry). Treat them differently in code.

5. **Retry timeout cascade** — If you retry forever or without backoff, you flood the broker. Set a max retry count (typically 5) and use exponential backoff (1s, 2s, 4s, 8s for totals ~15s). Document it.

6. **Idempotency key collision** — If you generate a new idempotency key on each retry, you lose deduplication. Use the same `sync_id` UUID for all retries of the same batch; only generate a new one for the next batch run.

7. **Missing segment/enum reference** — If your payload includes business domain values (segments, tiers, categories), list all valid values in an appendix. Don't make downstream teams guess or reverse-engineer from examples.

8. **Underspecifying monitoring** — "Log errors" is vague. Be concrete: log sync_id, HTTP status, attempt number, duration. Export metrics: publish count, latency histogram, retry count. Alert on specific thresholds (5 consecutive failures, retry exhaustion, latency p99 > 5s).

9. **Silent schema drift** — If downstream changes their payload format (adds required field, changes enum), your old code silently fails. Include a validation step in your monitoring: periodically verify segment keys against the reference; alert if you encounter an unknown key.

10. **No cross-team sign-off** — Contracts live at integration boundaries. Get buy-in from publisher team, broker team, consumer team, and product. Document who signed off and when.

---

## References

- `references/sherlock-polaris-sagemaker-2026.md` — Session example: SageMaker → Polaris user segmentation contract (66 segment keys, exponential backoff 1s→2s→4s→8s, per-user FIFO partition strategy). Includes payload shape, segment metadata, retry policy, HTTP contract, broker config, monitoring setup, deployment checklist, and lessons for future integrations.

---

## Version History

| Version | Date | Notes |
|---------|------|-------|
| 1.0 | 2026-08-07 | Initial umbrella skill; captured from SageMaker → Polaris contract authoring session |
