# Session Example: SageMaker → Polaris User Segmentation (DWH-5879)

## Context

User segmentation pipeline for coupon personalization: Sherlock (SageMaker-based ML job) publishes user segment assignments through Polaris (HTTP-wrapped Kafka broker) to Cosmos (user service). Ticket: DWH-5879.

## Key Pattern Elements

### Payload Structure

Batch-based with idempotency tracking:

```json
{
  "sync_id": "UUID v4",
  "data": [
    {
      "userId": integer,
      "add_segments": [
        {
          "group": "purchase_behavior" | "package_purchase_history",
          "key": "SEGMENT_KEY",
          "name": "Human Readable Name"
        }
      ],
      "remove_segments": ["KEY1", "KEY2"]
    }
  ]
}
```

**Why this shape:**
- `sync_id` (UUID v4 per batch) enables idempotency; deduplicates on retry
- `data` array: batches up to 10k users in single HTTP POST (amortizes overhead)
- `userId` on each record: partition key for Kafka routing
- `add_segments` and `remove_segments` allow atomic updates (not upsert-only)
- Two segment groups (purchase_behavior, package_purchase_history) prevent accidental overwrites

### Segment Metadata

66 total valid keys: 22 segment types × 3 categories

**Types (11 each per group):**
- purchase_behavior: new_convert, free_lister, almost_lost, early_dormant, first_purchased_lm, late_dormant, lost_user, loyal, occasional, reactivated_user, regular
- package_purchase_history: has_purchase_sundul, has_purchase_multilocation, has_purchase_hl, has_purchase_regular_quota, has_purchase_video, has_purchase_sl, has_purchase_dt, has_purchase_storefront, purchase_1_quota_only, purchase_2_to_5_quotas, purchase_more_than_5_quotas

**Categories:** MOTOR_BEKAS, MOBIL_BEKAS, JASA_LOWONGAN_KERJA

**Key format:** `{TYPE}_{CATEGORY}` (uppercase, underscores)

Example: `LOST_USER_MOTOR_BEKAS`, `HAS_PURCHASE_SUNDUL_MOBIL_BEKAS`

### Retry Strategy

Exponential backoff (concrete times):

| Attempt | Delay | Cumulative |
|---------|-------|-----------|
| 1st | immediate | 0s |
| 2nd (retry) | 1s | 1s |
| 3rd (retry) | 2s | 3s |
| 4th (retry) | 4s | 7s |
| 5th (retry) | 8s | 15s |

- Retry on: 5xx errors, timeouts, DNS errors
- Do NOT retry: 4xx errors (permanent, fix & resend)
- Max attempts: 5 (total ~15 seconds)

### HTTP Contract

```
Endpoint:    POST http://polaris.relevance.svc.cluster.local/event/user-segment-update

Headers (all required):
  Content-Type: application/json
  X-Publisher-Id: sherlock
  X-Partition-Id: {userId}  ← CRITICAL for per-user FIFO

Response:
  200 OK → {"status": "IN_OK"}
  4xx → {"status": "IN_ERROR_CLIENT", error: "..."}  (do not retry)
  5xx → {"status": "IN_ERROR_SERVER", error: "..."}  (retry with backoff)
```

### Partition & Ordering Strategy

**Partition key = `X-Partition-Id` header (userId)**

Example: if batch contains users [123, 456, 789]:
- User 123 → Partition 7 (consistent hash)
- User 456 → Partition 3 (consistent hash)
- User 789 → Partition 11 (consistent hash)

Each user's messages always go to same partition → Kafka guarantees FIFO within partition → Consumer processes user's segment updates sequentially.

**Implication:** No race conditions (concurrent updates from two SageMaker runs will process in order per user).

### Broker Infrastructure (Polaris)

- Topic: `user-segment-update`
- Partitions: 16 (parallelism for throughput)
- Replication factor: 5 (high availability)
- Retention: 7 days (replay / debugging window)

### Message Envelope (Polaris-Added)

What Polaris stores in Kafka:

```json
{
  "created_at": "ISO 8601",
  "id": "UUID",
  "from": "sherlock",
  "type": "user-segment-update",
  "payload": {
    "sync_id": "...",
    "data": [ ... ]  // Your original payload
  }
}
```

Consumers extract via `map = "$.payload"`.

### Monitoring

**Logging per batch:**
```
timestamp: 2026-08-07T14:35:00Z
sync_id: 550e8400-e29b-41d4-a716-446655440000
event: segment_batch_published
user_count: 10000
http_status: 200
attempt: 1
duration_ms: 1234
```

**Metrics to export:**
- `sherlock_segment_batches_published_total` (counter)
- `sherlock_segment_users_published_total` (counter)
- `sherlock_segment_batch_latency_ms` (histogram)
- `sherlock_segment_retry_count` (histogram)

**Alerts:**
- Batch fails after 5 retries (exhaustion)
- 3+ consecutive batches fail
- Latency p99 > 5s
- Unknown segment keys in payload

### Deployment Checklist

Before production launch:

- [ ] Endpoint configured in Sherlock code
- [ ] X-Publisher-Id and X-Partition-Id hardcoded
- [ ] Retry logic implemented (5 attempts, exponential backoff)
- [ ] sync_id generated per batch (UUID v4)
- [ ] Segment keys validated against 66-key reference
- [ ] Logging: batch sync_id, status, attempt, duration
- [ ] Metrics: publish count, latency, retry count
- [ ] Alerts: retry exhaustion, consecutive failures
- [ ] Tested in staging with 100+ sample batches
- [ ] NR dashboards configured
- [ ] On-call runbook prepared
- [ ] Data team trained on troubleshooting
- [ ] Cosmos team subscription registered

### Cross-Team Sign-Offs

- Data Engineering (Sherlock): Publisher spec ✓
- Infrastructure/SRE (Polaris): Broker integration ✓
- Backend/User Service (Cosmos): Consumer callback ✓
- Product/Analytics: Segment definitions ✓

---

## Artifacts

**Main contracts:**
- `/home/grace_yudha/bruh-vault/Works/Contracts/API Contract - [Sherlock] [SageMaker] to Polaris.md` (650+ lines, publisher-only focus)
- `/home/grace_yudha/bruh-vault/Works/Contracts/API Contract - Sherlock SageMaker to Cosmos via Polaris.md` (836 lines, full integration)

**Companion docs:**
- `/home/grace_yudha/bruh-vault/Works/Contracts/QUICK_REFERENCE - SageMaker to Polaris.md` (developer cheatsheet)
- `/home/grace_yudha/bruh-vault/Works/Contracts/README.md` (project summary & usage guide)

---

## Lessons for Future Contracts

1. **Always get consumer spec first** — This session consulted Cosmos team's reference payload before designing. That avoided weeks of rework in staging.

2. **Use idempotency keys aggressively** — UUID v4 sync_id per batch enables safe retries and deduplication at scale.

3. **Partition key is load-bearing** — The X-Partition-Id header (userId) is not optional; it's how per-user FIFO ordering works.

4. **Companion docs matter** — The quick reference is the actual daily reference. Publisher contract is the spec. Both needed.

5. **Enumerate enums completely** — 66 segment keys are listed in full. Don't make downstream teams guess or reverse-engineer.

6. **Explicit retry policy** — "Don't retry 4xx; DO retry 5xx" is clearer than "implement smart retries". Concrete backoff times (1s, 2s, 4s, 8s) are better than "exponential".

7. **Cross-team sign-off is non-negotiable** — This contract lives at integration boundaries. Publisher, broker, consumer, and product all need to review and agree.

---

## Related Techniques

- **Batching for throughput:** 10k users/batch amortizes HTTP overhead (single request instead of 10k)
- **Exponential backoff:** Prevents cascade failures; concrete times prevent infinite loops
- **UUID idempotency:** Replay-safe; works across retries and Kafka retention windows
- **Partition strategy:** Scales horizontally; ensures ordering per entity (user)
- **DLT pattern:** Failed messages moved aside (not retried forever) and can be replayed after fix
