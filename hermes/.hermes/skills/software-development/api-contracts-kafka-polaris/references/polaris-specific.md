# Polaris-Specific Reference

This file contains Polaris-specific endpoints, subscription configuration details, and troubleshooting guidance.

## Polaris Endpoints

### Publish Message

**Endpoint**:
```
POST http://polaris.{region}.svc.cluster.local/event/{topic-name}
```

**Regions**:
- AP-SouthEast-1: `http://polaris.relevance.svc.cluster.local`
- EU-West-1: (use region-specific URL)

**Required Headers**:
- `X-Publisher-Id`: Application name (e.g., `sherlock`)
- `X-Partition-Id`: Entity ID for ordering (e.g., `userId`, `itemId`)
- `Content-Type`: `application/json`

**Optional Headers**:
- `X-Event`: Event type / topic name (overrides endpoint path)

**Response Codes**:
- `200`: `Status:IN_OK` — Message stored in Kafka
- `400, 404, 416`: `Status:IN_ERROR_CLIENT` — Invalid request
- `500`: `Status:IN_ERROR_SERVER` — Temporary failure (retry safe)

**Wrapped Message Format** (in Kafka):
```json
{
  "created_at": "2026-08-07T14:35:00.123Z",
  "id": "UUID",
  "from": "sherlock",
  "type": "user-segment-update",
  "payload": { ... your original message ... }
}
```

### Admin: Subscription Management

**Endpoint**:
```
POST https://polaris.internal.apps.prd.{region}.horizontals.olx.org/admin/sub/connected
```

**Regions**:
- AP-SouthEast-1: `https://polaris.internal.apps.prd.ap-southeast-1.horizontals.olx.org`
- EU-West-1: `https://polaris.internal.apps.prd.eu-west-1.horizontals.olx.org`

**Subscription Fields**:

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `id` | String | ✓ | Consumer group ID (Kafka `group.id`); e.g., `cosmos-user-service` |
| `name` | String | ✓ | Topic name; must pre-exist in Kafka |
| `callback` | URL | ✓ | Consumer webhook URL (e.g., `http://cosmos.svc.cluster.local/webhooks/segment-update`) |
| `map` | JMESPath | ✓ | Projection to extract from Polaris envelope; use `$.payload` to unwrap |
| `filter` | JMESPath | ✗ | Optional filtering rule; e.g., `$.payload[?(@.sync_id != null)]` |
| `authorization` | String | ✗ | Auth header: `Bearer {token}` or `Basic {base64}` |
| `retries` | Integer | ✗ | Max retry attempts (default: 5) |
| `retriesDelay` | Integer | ✗ | Delay in ms between retries (default: 5000) |
| `requestTimeout` | Integer | ✗ | Request timeout in ms (default: varies; recommend 10000 for slow consumers) |
| `publishToDlt` | Boolean | ✗ | Send failed messages to DLT after retry exhaustion (default: false; recommend true) |

### Admin: List Subscriptions

**Endpoint**:
```
GET https://polaris.internal.apps.prd.{region}.horizontals.olx.org/admin/sub/connected
```

Returns all active subscriptions across the cluster.

### Admin: Delete Subscription

**Endpoint**:
```
DELETE https://polaris.internal.apps.prd.{region}.horizontals.olx.org/admin/sub/connected/{groupId}/{topic}
```

Stops Polaris from delivering messages for that subscription. Wait ~5 minutes for Kafka rebalance.

### Monitoring: Metrics

**Endpoint**:
```
GET https://polaris.internal.apps.prd.{region}.horizontals.olx.org/admin/sub/connected/metrics
```

Returns processing, consumption, and delivery metrics for each subscription granted on the current node.

---

## Subscription Configuration Template

```json
{
  "id": "cosmos-user-service",
  "name": "user-segment-update",
  "callback": "http://cosmos.user.svc.cluster.local/webhooks/segment-update",
  "map": "$.payload",
  "filter": null,
  "authorization": "Bearer {token}",
  "retries": 5,
  "retriesDelay": 5000,
  "requestTimeout": 10000,
  "publishToDlt": true
}
```

**How to register**:
```bash
curl -XPOST \
  -H "Content-Type: application/json" \
  -d @subscription.json \
  https://polaris.internal.apps.prd.ap-southeast-1.horizontals.olx.org/admin/sub/connected
```

---

## Partition Keys & Ordering

### Default Partitioning (if X-Partition-Id not set)

- Topics starting with `item_*` → Partitioned by `$.payload.adId`
- Topics starting with `user_*` → Partitioned by `$.payload.userId`

**Recommendation**: Always set `X-Partition-Id` explicitly to avoid surprises.

### Example: User Segments

```
X-Partition-Id: 12345  # userId = 12345

All messages for user 12345 will:
  1. Land in the same Kafka partition
  2. Be delivered to Cosmos in FIFO order
  3. Serialize mutations for that user (no concurrent updates)
```

---

## Message Reception Contract (Publisher → Polaris)

| Response | Logs As | Meaning | Action |
|----------|---------|---------|--------|
| 200 | `Status:IN_OK` | Message accepted, stored in Kafka | Continue |
| 400 | `Status:IN_ERROR_CLIENT` | Bad request (invalid JSON, missing fields, etc.) | Fix and retry |
| 404 | `Status:IN_ERROR_CLIENT` | Topic does not exist | Create topic first |
| 416 | `Status:IN_ERROR_CLIENT` | Out of range (partition ID invalid?) | Fix partition ID |
| 500 | `Status:IN_ERROR_SERVER` | Polaris internal error | Exponential backoff |

**Retry Strategy for Publisher**:
```
if (response.status >= 500) {
  retry with exponential backoff (1s, 2s, 4s, 8s, 16s)
} else if (response.status >= 400) {
  do not retry; fix request manually
}
```

---

## Message Transfer Contract (Polaris → Consumer)

| Response | Logs As | Meaning | Action |
|----------|---------|---------|--------|
| 200 | `Status:OUT_OK` | Message processed successfully | Move to next |
| 400, 404 | `Status:OUT_LOST_UNRETRIABLE` | Consumer error (schema, validation) | No retry; to DLT if enabled |
| 500 | `Status:OUT_LOST_UNRETRIABLE` | Consumer internal error | No retry; to DLT if enabled |
| 408, 416 | `Status:OUT_RETRY` | Timeout, temporary unavailable | Retry with backoff |
| 502, 503 | `Status:OUT_RETRY` | Gateway error, service unavailable | Retry with backoff |
| Connection timeout | `Status:OUT_RETRY` | Network issue | Retry with backoff |

**Retry Strategy for Polaris**:
```
if (response.status >= 500 || timeout || connection error) {
  retry up to N times with delay between each
  if (retries exhausted && publishToDlt) {
    send to DLT: {topic}_{subscriptionId}_DLQ
  } else {
    log Status:OUT_LOST_RETRY_EXHAUSTED
  }
} else if (response.status >= 400) {
  discard immediately
  if (publishToDlt) {
    send to DLT
  }
}
```

---

## Dead Letter Topics (DLT)

**Format**: `{originalTopic}_{subscriptionId}_DLQ`

**Example**: `user-segment-update_cosmos-user-service_DLQ`

**When Messages Land There**:
1. Consumer returns non-retriable error (4xx)
2. Retriable errors exhaust (5 retries, then DLT)

**Recovery**:
1. Identify root cause (schema mismatch, constraint, typo, etc.)
2. Fix consumer or producer
3. Re-publish message to DLT or manually retry original topic
4. Monitor DLT count in NR dashboards

**Monitoring**:
- NR metric: `DLT Message Count`
- Alert: If > 10/min for 5 minutes, wake on-call

---

## New Relic Dashboards

### AP-SouthEast-1
- **URL**: https://insights.newrelic.com/accounts/1512067/dashboards/822579
- **Metrics**:
  - Message Inbound (per topic)
  - Message Delivery Time (p50, p99)
  - DLT Message Count
  - Consumer Lag

### EU-West-1
- **URL**: https://insights.newrelic.com/accounts/1512067/dashboards/822747
- **Same metrics as AP-SouthEast-1**

### Alert Thresholds

| Metric | Threshold | Action |
|--------|-----------|--------|
| Message Inbound | Drops to 0 for 5 min | Check producer; check Kafka broker |
| Delivery Time p99 | > 30s | Investigate consumer latency; check network; add Polaris pods |
| DLT Count | > 10/min | Wake on-call; review DLT messages; contact producer/consumer team |
| Consumer Lag | Growing unbounded | Possible Polaris or Kafka rebalance; investigate broker logs |

---

## Troubleshooting

### Symptoms: Messages Stuck, Not Delivered

**Checks**:
1. Is subscription registered? `GET /admin/sub/connected`
2. Is consumer webhook responding? `curl http://consumer-svc/webhook`
3. What does the consumer log say? Check for 400/500 errors
4. Any messages in DLT? `{topic}_{groupId}_DLQ`

**Recovery**:
```bash
# Delete and re-register the subscription (resets consumer group)
curl -XDELETE \
  https://polaris.internal.apps.prd.ap-southeast-1.horizontals.olx.org/admin/sub/connected/cosmos-user-service/user-segment-update

# Wait 5 minutes for Kafka rebalance

# Re-register subscription
curl -XPOST -d @subscription.json \
  https://polaris.internal.apps.prd.ap-southeast-1.horizontals.olx.org/admin/sub/connected
```

### Symptoms: Consumer Lag Growing

**Checks**:
1. Is consumer processing fast enough? `curl http://consumer-svc/health`
2. Is database saturated? Check write latency
3. Any errors in consumer logs?

**Quick Fixes**:
- Increase `requestTimeout` in subscription (e.g., 30000 ms)
- Scale consumer pods (add more replicas)
- Increase Kafka partitions (if bottleneck is inbound throughput)

### Symptoms: DLT Filling Up

**Checks**:
1. Retrieve sample message from DLT
2. Identify error pattern (schema, constraint, missing field, typo?)
3. Which team owns the fix?

**Recovery**:
1. Fix root cause
2. Deploy fix
3. Replay DLT messages (manual or automated script)

---

## Consumer Implementation Checklist

- [ ] Implement webhook endpoint (accept POST, return 200 on success)
- [ ] Validate `sync_id` is not already processed (dedup)
- [ ] Validate all segment/event keys against catalog
- [ ] Log on every inbound webhook (for debugging)
- [ ] Export metrics (received, processed, failed)
- [ ] Handle retriable errors (500) by returning 500 (let Polaris retry)
- [ ] Handle non-retriable errors (400) by returning 400 (no retry)
- [ ] Store auth token in secure location (not in code)
- [ ] Test with Polaris sandbox subscription first
- [ ] Monitor DLT and alerts
