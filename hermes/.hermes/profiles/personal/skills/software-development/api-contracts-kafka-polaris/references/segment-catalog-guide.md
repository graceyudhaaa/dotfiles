# Segment & Event Catalog Reference

This file documents how to structure and maintain segment/event type catalogs in API contracts.

## Purpose

A catalog is an **authoritative list of all valid enumerated values** (segment keys, event types, status codes, etc.) that producer and consumer must recognize. It prevents typos and mismatches.

## Why Catalogs Matter

**Pitfall**: Producer sends `LOTZ_USER_MOTOR_BEKAS` (typo); consumer validates and rejects with 400. Message lands in DLT. Unclear which side is wrong.

**Prevention**: Maintain a shared catalog. Consumer validates inbound against it. Producer must validate before sending.

---

## Example: User Segment Catalog

From the Sherlock → Cosmos use case:

### Structure

**Two Segment Groups**:
1. `purchase_behavior` — Predictive (SageMaker-computed)
2. `package_purchase_history` — Historical (feature adoption)

**Categories** (all three apply to most segments):
- `MOTOR_BEKAS` (Motors category)
- `MOBIL_BEKAS` (Vehicles category)
- `JASA_LOWONGAN_KERJA` (Services & Jobs category)

**Format**: `{TYPE}_{CATEGORY}` (e.g., `LOST_USER_MOTOR_BEKAS`)

### Purchase Behavior Segments (11 types)

| Type | Description | Motor Bekas | Mobil Bekas | Jasa & Lowongan Kerja |
|------|-------------|-------------|-------------|----------------------|
| new_convert | Recently made first purchase | `NEW_CONVERT_MOTOR_BEKAS` | `NEW_CONVERT_MOBIL_BEKAS` | `NEW_CONVERT_JASA_LOWONGAN_KERJA` |
| free_lister | Posts items; no purchases | `FREE_LISTER_MOTOR_BEKAS` | `FREE_LISTER_MOBIL_BEKAS` | `FREE_LISTER_JASA_LOWONGAN_KERJA` |
| almost_lost | Inactive; still recoverable | `ALMOST_LOST_MOTOR_BEKAS` | `ALMOST_LOST_MOBIL_BEKAS` | `ALMOST_LOST_JASA_LOWONGAN_KERJA` |
| early_dormant | Early inactivity signals | `EARLY_DORMANT_MOTOR_BEKAS` | `EARLY_DORMANT_MOBIL_BEKAS` | `EARLY_DORMANT_JASA_LOWONGAN_KERJA` |
| first_purchased_lm | First purchase last month | `FIRST_PURCHASED_LM_MOTOR_BEKAS` | `FIRST_PURCHASED_LM_MOBIL_BEKAS` | `FIRST_PURCHASED_LM_JASA_LOWONGAN_KERJA` |
| late_dormant | Extended inactivity | `LATE_DORMANT_MOTOR_BEKAS` | `LATE_DORMANT_MOBIL_BEKAS` | `LATE_DORMANT_JASA_LOWONGAN_KERJA` |
| lost_user | Confirmed inactive → re-engagement | `LOST_USER_MOTOR_BEKAS` | `LOST_USER_MOBIL_BEKAS` | `LOST_USER_JASA_LOWONGAN_KERJA` |
| loyal | Consistent repeat buyer | `LOYAL_MOTOR_BEKAS` | `LOYAL_MOBIL_BEKAS` | `LOYAL_JASA_LOWONGAN_KERJA` |
| occasional | Infrequent but active | `OCCASIONAL_MOTOR_BEKAS` | `OCCASIONAL_MOBIL_BEKAS` | `OCCASIONAL_JASA_LOWONGAN_KERJA` |
| reactivated_user | Previously dormant, now active | `REACTIVATED_USER_MOTOR_BEKAS` | `REACTIVATED_USER_MOBIL_BEKAS` | `REACTIVATED_USER_JASA_LOWONGAN_KERJA` |
| regular | Regular steady buyer | `REGULAR_MOTOR_BEKAS` | `REGULAR_MOBIL_BEKAS` | `REGULAR_JASA_LOWONGAN_KERJA` |

### Package Purchase History Segments (11 types)

| Type | Description | Motor Bekas | Mobil Bekas | Jasa & Lowongan Kerja |
|------|-------------|-------------|-------------|----------------------|
| has_purchase_sundul | Purchased Sundul package | `HAS_PURCHASE_SUNDUL_MOTOR_BEKAS` | `HAS_PURCHASE_SUNDUL_MOBIL_BEKAS` | `HAS_PURCHASE_SUNDUL_JASA_LOWONGAN_KERJA` |
| has_purchase_multilocation | Multi-location listing | `HAS_PURCHASE_MULTILOCATION_MOTOR_BEKAS` | `HAS_PURCHASE_MULTILOCATION_MOBIL_BEKAS` | — |
| has_purchase_hl | Purchased Highlight package | `HAS_PURCHASE_HL_MOTOR_BEKAS` | `HAS_PURCHASE_HL_MOBIL_BEKAS` | `HAS_PURCHASE_HL_JASA_LOWONGAN_KERJA` |
| has_purchase_regular_quota | Regular quota purchase | `HAS_PURCHASE_REGULAR_QUOTA_MOTOR_BEKAS` | `HAS_PURCHASE_REGULAR_QUOTA_MOBIL_BEKAS` | `HAS_PURCHASE_REGULAR_QUOTA_JASA_LOWONGAN_KERJA` |
| has_purchase_video | Video ads purchase | `HAS_PURCHASE_VIDEO_MOTOR_BEKAS` | `HAS_PURCHASE_VIDEO_MOBIL_BEKAS` | `HAS_PURCHASE_VIDEO_JASA_LOWONGAN_KERJA` |
| has_purchase_sl | Spotlight package | `HAS_PURCHASE_SL_MOTOR_BEKAS` | `HAS_PURCHASE_SL_MOBIL_BEKAS` | `HAS_PURCHASE_SL_JASA_LOWONGAN_KERJA` |
| has_purchase_dt | Discount Tag | `HAS_PURCHASE_DT_MOTOR_BEKAS` | `HAS_PURCHASE_DT_MOBIL_BEKAS` | — |
| has_purchase_storefront | Storefront | `HAS_PURCHASE_STOREFRONT_MOTOR_BEKAS` | `HAS_PURCHASE_STOREFRONT_MOBIL_BEKAS` | `HAS_PURCHASE_STOREFRONT_JASA_LOWONGAN_KERJA` |
| purchase_1_quota_only | Purchased exactly 1 quota | `PURCHASE_1_QUOTA_ONLY_MOTOR_BEKAS` | `PURCHASE_1_QUOTA_ONLY_MOBIL_BEKAS` | `PURCHASE_1_QUOTA_ONLY_JASA_LOWONGAN_KERJA` |
| purchase_2_to_5_quotas | 2–5 quota purchases | `PURCHASE_2_TO_5_QUOTAS_MOTOR_BEKAS` | `PURCHASE_2_TO_5_QUOTAS_MOBIL_BEKAS` | `PURCHASE_2_TO_5_QUOTAS_JASA_LOWONGAN_KERJA` |
| purchase_more_than_5_quotas | 5+ quota purchases | `PURCHASE_MORE_THAN_5_QUOTAS_MOTOR_BEKAS` | `PURCHASE_MORE_THAN_5_QUOTAS_MOBIL_BEKAS` | `PURCHASE_MORE_THAN_5_QUOTAS_JASA_LOWONGAN_KERJA` |

**Total**: 22 types × 3 categories = 66 valid keys (some combinations not available; see "—" above)

---

## How to Build a Catalog

### Step 1: Identify All Enums

List every enumerated value in your payload:
- Segment/event types
- Status codes
- Flags
- Categorical fields

### Step 2: Organize by Group & Category

If your enums have structure, use a multi-level table:

```
{GROUP}_{CATEGORY}_{TYPE}
```

Example:
- `purchase_behavior` = group
- `MOTOR_BEKAS` = category
- `LOST_USER` = type
- Full key: `LOST_USER_MOTOR_BEKAS`

### Step 3: Create Authoritative Table

| Group | Type | Category | Key | Name | Description |
|-------|------|----------|-----|------|-------------|
| purchase_behavior | lost_user | Motor Bekas | LOST_USER_MOTOR_BEKAS | Lost User - Motor Bekas | User inactive; re-engagement candidate |
| ... | | | | | |

### Step 4: Add to Contract & Appendix

Include in two places:
1. **Section 6** (Data Semantics): Brief overview of groups/categories
2. **Section 13** (Appendix): Full authoritative table

### Step 5: Consumer Validation

Consumer must validate on inbound:

```python
VALID_SEGMENT_KEYS = {
    "LOST_USER_MOTOR_BEKAS",
    "LOST_USER_MOBIL_BEKAS",
    "NEW_CONVERT_MOTOR_BEKAS",
    # ... all 66
}

@app.post("/webhooks/segment-update")
def on_segment_update(event):
    for user_segment in event.data:
        for add_seg in user_segment.add_segments:
            if add_seg.key not in VALID_SEGMENT_KEYS:
                return {"error": f"Invalid segment key: {add_seg.key}"}, 400
        for remove_key in user_segment.remove_segments:
            if remove_key not in VALID_SEGMENT_KEYS:
                return {"error": f"Invalid segment key: {remove_key}"}, 400
    # process...
```

### Step 6: Producer Validation

Producer should validate before sending:

```python
VALID_KEYS = [...]  # Same list as consumer

def publish_segments(user_segments):
    for seg in user_segments:
        for key in seg.keys:
            assert key in VALID_KEYS, f"Unknown key: {key}"
    # send to Polaris...
```

---

## Maintenance

### When to Update

- **New segment type launched**: Add row to catalog, update both producer and consumer
- **Segment renamed**: Deprecate old key, add new key (handle both for N months)
- **Segment retired**: Mark as deprecated (don't delete; handle backward compat)

### Versioning

Consider adding a version field:

```json
{
  "catalog_version": "1.2.0",
  "last_updated": "2026-08-07",
  "segments": [...]
}
```

### Communication

- **When adding**: Announce in team Slack; give 2-week notice for producers to update
- **When retiring**: Provide 30-day grace period; log deprecation warnings
- **When changing**: Always increment version; ensure backward compatibility

---

## Common Mistakes

1. **Missing catalog**: Teams guess at valid keys → typos → DLT fills up
2. **Catalog out of sync**: Producer can send keys consumer doesn't recognize
3. **No validation code**: Consumer accepts any string as segment key
4. **Silent ignoring**: Consumer silently ignores unknown keys (hard to debug)
5. **No version**: Unclear which keys are current vs deprecated

---

## Validation Code Template

```python
# constants.py
SEGMENT_KEYS = {
    # purchase_behavior
    "LOST_USER_MOTOR_BEKAS",
    "LOST_USER_MOBIL_BEKAS",
    "LOST_USER_JASA_LOWONGAN_KERJA",
    # ... all 66
}

# webhook.py
from constants import SEGMENT_KEYS

def validate_segment_key(key: str) -> bool:
    if key not in SEGMENT_KEYS:
        logger.error("invalid_segment_key", key=key, valid_keys=SEGMENT_KEYS)
        return False
    return True

@app.post("/webhooks/segment-update")
def on_segment_update(event: SegmentUpdateEvent):
    for user_data in event.data:
        for add_seg in user_data.add_segments:
            if not validate_segment_key(add_seg.key):
                return {"error": f"Invalid segment key: {add_seg.key}"}, 400
        for remove_key in user_data.remove_segments:
            if not validate_segment_key(remove_key):
                return {"error": f"Invalid segment key: {remove_key}"}, 400
    # process segments...
    return {"status": "ok"}, 200
```
