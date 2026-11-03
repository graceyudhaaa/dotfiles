# API Contract Template: {Producer} → {Topic} → {Consumer}

Use this outline to structure a production API contract for a Kafka/Polaris event stream.

## 1. Overview

**Purpose**: [Brief: what problem does this data flow solve?]

**Parties**:
- **Producer**: [Name and team; e.g., Sherlock (Data Engineering)]
- **Broker**: Polaris (HTTP-wrapped Kafka)
- **Consumer**: [Name and team; e.g., Cosmos (User Service)]

**Scope**: [e.g., "User segment assignments for coupon personalization"]

---

## 2. Architecture

```
[Producer]
    ↓ HTTP POST
[Polaris Broker]
    ├─ Topic: {topic-name}
    └─ Subscription: {consumer-group}
    ↓ HTTP Callback
[Consumer Webhook]
    ↓ Process & Store
[Consumer Data Store]
```

---

## 3. Publisher Contract

### Endpoint

```
POST http://polaris.{region}.svc.cluster.local/event/{topic-name}
```

**Example**:
```
POST http://polaris.relevance.svc.cluster.local/event/user-segment-update
```

### Headers

| Header | Value | Required | Notes |
|--------|-------|----------|-------|
| `X-Publisher-Id` | [Your app name] | ✓ | E.g., `sherlock` |
| `X-Partition-Id` | [Entity ID] | ✓ | E.g., `{userId}` for per-user ordering |
| `Content-Type` | `application/json` | ✓ | |

### Request Body

[Describe root-level structure, include example JSON]

### Response Contract

| Status | Meaning | Retry? |
|--------|---------|--------|
| 200 | `Status:IN_OK` — message accepted | No |
| 4xx | `Status:IN_ERROR_CLIENT` — invalid request | No |
| 5xx | `Status:IN_ERROR_SERVER` — temporary failure | Yes (exponential backoff) |

### Retry Policy

- **Attempts**: 5
- **Backoff**: 1s → 2s → 4s → 8s → 16s (exponential)
- **Only on**: 5xx errors
- **Never on**: 4xx errors

---

## 4. Subscriber Contract

### Polaris Subscription Registration

**Endpoint**:
```
POST https://polaris.internal.apps.prd.{region}.horizontals.olx.org/admin/sub/connected
```

**Subscription JSON**:
```json
{
  "id": "{consumer-group-name}",
  "name": "{topic-name}",
  "callback": "http://{consumer-svc}.svc.cluster.local/webhooks/{endpoint}",
  "map": "$.payload",
  "filter": "[optional JMESPath filter]",
  "authorization": "Bearer {token}",
  "retries": 5,
  "retriesDelay": 5000,
  "requestTimeout": 10000,
  "publishToDlt": true
}
```

### Webhook Endpoint

**Method**: POST

**URL**: [Consumer webhook URL]

**Headers**: Polaris adds `Authorization: Bearer {token}` from subscription config

**Body**: [Expected request body schema; usually `$.payload` unwrapped]

### Consumer Acknowledgment

| Status | Meaning |
|--------|---------|
| 200 | Message processed successfully; move to next |
| 408, 502, 503, timeout | Retriable error; Polaris retries with backoff |
| 400, 404, 500 | Non-retriable; message discarded (or sent to DLT) |

### Retry Policy

- **Attempts**: 5 (Polaris-driven)
- **Delay**: 5000 ms between attempts
- **Timeout**: 10000 ms per request (adjust if consumer is slow)
- **DLT**: Failed messages after retry exhaustion land in `{topic}_{subscription_id}_DLQ`

---

## 5. Payload Schema

### Root Level

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| [field1] | [type] | ✓ | [description] |
| [field2] | [type] | ✗ | [description] |

### Example Payload

```json
[Example JSON]
```

---

## 6. Data Semantics

### Idempotency

- **Key**: `sync_id` (UUID v4 at root level)
- **Uniqueness**: Identifies a batch; publisher can retry with same `sync_id`
- **Consumer Dedup**: Must maintain `CREATE UNIQUE INDEX idx_sync_id ON batches(sync_id)`
- **Behavior**: Duplicate `sync_id` → skip processing (idempotent)

### Message Ordering

- **Partition Key**: `X-Partition-Id` header value (e.g., userId)
- **Guarantee**: All messages for same partition are FIFO-ordered at consumer
- **Implication**: All mutations for one entity are serialized (no data races)

### Segment/Event Types

[Full table of all valid enumerated values; see example below]

| Type | Group | Category | Key | Name |
|------|-------|----------|-----|------|
| [type] | [group] | [category] | [KEY] | [Human Name] |

---

## 7. Error Scenarios & Recovery

### Scenario: Invalid Segment Key

**Producer Error**: Sends typo (e.g., `LOTZ_USER_MOTOR_BEKAS` instead of `LOST_USER_MOTOR_BEKAS`)

**Consumer Action**: Returns 400 Bad Request

**Polaris Action**: Logs `Status:OUT_LOST_UNRETRIABLE`, sends to DLT

**Recovery**: Fix key in producer, replay from DLT

### Scenario: Database Constraint Violation

**Consumer Error**: Unique constraint fails on user_id + segment_key

**Consumer Action**: Returns 500 Internal Server Error

**Polaris Action**: Retries up to 5 times with 5s delay

**Recovery**: Ops fixes schema, consumer retries automatically; or replay from DLT if exhausted

### Scenario: Consumer Down

**Polaris Action**: Attempts callback, gets connection refused

**Polaris Action**: Retries 5 times; after exhaustion, sends to DLT

**Recovery**: Bring consumer back up; alert wakes on-call; replay DLT

---

## 8. Monitoring & Observability

### New Relic Dashboards

- **AP-SouthEast-1**: https://insights.newrelic.com/accounts/1512067/dashboards/822579
- **EU-West-1**: https://insights.newrelic.com/accounts/1512067/dashboards/822747

### Key Metrics

| Metric | Alert Threshold | Action |
|--------|-----------------|--------|
| Message Inbound | Drops to 0 for 5min | Check producer; check Kafka |
| Message Delivery Time (p99) | > 30s | Check consumer latency; add partitions if needed |
| DLT Message Count | > 10/min | Wake on-call; investigate schema/data issues |
| Consumer Lag | Unbounded growth | Possible Polaris bug or rebalance |

### Consumer Instrumentation

Log on every inbound webhook:
```python
logger.info("webhook_received", userId=event.userId, sync_id=event.sync_id, segments_added=len(event.data[0].add_segments))
```

Export metrics:
- `consumer_webhook_received_total` (counter)
- `consumer_webhook_processed_total` (counter)
- `consumer_webhook_failed_total` (counter, by error type)
- `consumer_webhook_latency_ms` (histogram)

---

## 9. Example Flows

### Happy Path: User Becomes "Lost"

```
1. Producer: Identifies user 123 as "lost_user"
2. POST to Polaris with sync_id, userId=123, add_segment=LOST_USER_MOTOR_BEKAS
3. Polaris: 200 OK, stores in topic
4. Polaris: Delivers to consumer webhook
5. Consumer: Validates segment key, inserts into DB
6. Consumer: Returns 200 OK
7. Polaris: Logs Status:OUT_OK
8. Downstream: Coupon service queries Cosmos, sees LOST_USER_MOTOR_BEKAS, serves re-engagement coupon
```

### Error Path: Invalid Segment Key

```
1. Producer: Sends typo LOTZ_USER_MOTOR_BEKAS
2. Consumer: Validates against catalog, rejects 400
3. Polaris: Logs Status:OUT_LOST_UNRETRIABLE, sends to DLT
4. Ops: Alerted, investigates DLT
5. Ops: Contacts producer team
6. Producer: Fixes typo, replays from DLT
7. On replay: Happy path (see above)
```

### Bulk Update: 10k Users

```
1. Producer: Batch compute segments for 10k users
2. POST to Polaris with sync_id, data=[{userId:1, ...}, {userId:2, ...}, ...]
3. Polaris: Stores entire batch, 200 OK
4. Polaris: Delivers to consumer (entire batch in one webhook)
5. Consumer: Processes each user sequentially or in parallel (safe; different userIds)
6. Consumer: Deduplicates by sync_id, returns 200
7. Result: All 10k users' segments updated within ~30s (p99)
```

---

## 10. SLA & Guarantees

| Metric | Target | Notes |
|--------|--------|-------|
| Latency (p99) | < 30 seconds | Producer → Consumer, end-to-end |
| Availability | 99.9% | Polaris + Consumer uptime |
| Ordering | Per-entity FIFO | Guaranteed by partition key |
| Deduplication | Idempotent via sync_id | Consumer must implement dedup |
| Data Freshness | < 1 hour | [Your pipeline schedule] |

---

## 11. Rollout Plan

### Phase 1: Sandbox (Week 1)
- Deploy consumer endpoint in staging
- Register staging subscription in Polaris
- Send test batches from producer sandbox
- Validate schema, ordering, retry logic

### Phase 2: Pilot (Week 2)
- Enable for 1% of real users in production
- Monitor DLT count, latency, error rates
- Scale to 10% if stable

### Phase 3: GA (Week 3)
- Roll out to 100%
- Monitoring dashboards active
- On-call rotation established

---

## 12. Contacts & Escalation

| Role | Team | Slack | On-Call |
|------|------|-------|---------|
| Producer Owner | [Team] | [Channel] | [Rotation] |
| Consumer Owner | [Team] | [Channel] | [Rotation] |
| Polaris Owner | Infrastructure | #infrastructure | SRE (24/7) |

---

## 13. Appendix: Segment/Event Catalog

**Complete list of all valid enumerated values (e.g., segment keys, event types, status codes).**

| Group | Type | Category | Key | Name |
|-------|------|----------|-----|------|
| purchase_behavior | lost_user | Motor Bekas | LOST_USER_MOTOR_BEKAS | Lost User - Motor Bekas |
| purchase_behavior | lost_user | Mobil Bekas | LOST_USER_MOBIL_BEKAS | Lost User - Mobil Bekas |
| [etc.] | | | | |

---

## 14. Sign-Off

- [ ] Producer Team — Reviewed & Approved
- [ ] Consumer Team — Reviewed & Approved  
- [ ] Polaris/Infrastructure — Reviewed & Approved
- [ ] Product/Business — Reviewed & Approved
