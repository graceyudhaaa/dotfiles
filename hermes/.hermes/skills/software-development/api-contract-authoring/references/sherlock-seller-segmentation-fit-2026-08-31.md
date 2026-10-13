# Fitting Sherlock Seller Segmentation to the Polaris Contract (2026-08-31)

Session context: DWH-5922 branch `update-payload-for-polaris-api-contract` in `~/code/sherlock`. The
`{sync_id, data}` envelope already existed; the contract fit found three config/code gaps, fixed with
TDD, then verified via a full offline capture + programmatic comparison.

## Gaps found (contract clauses the code did not implement)

1. **Topic placeholder in config.** `config/settings.toml` had `topic_name = "testCoupon"` (dev AND prd
   sections); the contract requires `userSegmentSync`. Grep the whole repo for the placeholder — it
   lives in config, not the sender. Also fixed stale doc references (`user-segment-update` endpoint in
   the vault contracts/quick-reference).
2. **Per-entity operation limit.** Contract: max 50 combined `add_segments` + `remove_segments` ops per
   user per batch; a user with 60 ops must appear as multiple `data` entries (50 + 10). Implemented as
   `_split_user_operations()` feeding `build_batches(mutations, batch_size, max_ops_per_user=50)`:
   build an ordered op list (adds then removes), chunk by 50, regroup each chunk into
   `{user_id, add_segments, remove_segments}` entries. Order preserved per list.
3. **Throttling.** Contract: "publisher must apply a configurable delay between sending batches."
   Added `--batch_delay_seconds` (default "0", value pending staging verification) wired config →
   pipeline args → `publish_batches(..., batch_delay_seconds=0.0)`, sleeping before each batch after
   the first when > 0. Config key `batch_delay_seconds` added to both env sections.

## TDD fit

Wrote 6 new tests first (config topic via tomllib, >50-op split shapes, split-across-batches with
batch_size=1, delay applied, delay skipped at 0) — 5 failed for the right reasons, then all passed.
Run pytest via `uv run --with pytest` (pytest is not in the project dev group). Ruff + ty via
`uv run --with ruff ...` / `uv run --with ty ...`.

## Offline capture (production path, no network)

1. Standalone-load the job file so SageMaker execution semantics are preserved:
   `importlib.util.spec_from_file_location("standalone_send_to_polaris", sender_path)`.
   **Pitfall:** register `sys.modules["standalone_send_to_polaris"] = module` BEFORE `exec_module`,
   otherwise pydantic `PolarisBatchPayload.model_validate()` fails with
   `PydanticUserError: ... not fully defined; you should define UUID4, then call model_rebuild()` —
   only at validation time, not import.
2. Read real snapshots (`experiments/data/segmentation_result_{18,17}_08_2026.csv`, ~480k rows, gitignored),
   `build_mutations(current, previous)` → `build_batches(mutations, batch_size=100)` → serialize each
   batch via `PolarisBatchPayload.model_validate(b).model_dump(mode="json")` (the exact production
   serialization path).
3. Persist artifact `experiments/data/Seller Segmentation Polaris Test Run Payload 2026-08-31.json`
   (gitignored via `*experiments/*`): `{network_call_made: false, request: {method, url, headers,
   payload: batch0}, batches: [...all 16...], run_summary: {...}}`. Include batch sizes, aggregate
   add/remove counts, max combined ops per entry, envelope/entry key sets, `all_sync_ids_are_uuid4`.

Result: 1,517 mutations, 13,156 adds, 218 removes, 16 batches (15x100 + 1x17), max 10 ops/entry.

## Programmatic comparison vs contract

Second script parsed the artifact + contract markdown, extracted the catalog keys from the contract's
Section 7 tables (regex `` `([A-Z][A-Z0-9_]+)` `` filtered to segment prefixes) and from the
authoritative segment-directory CSV, then checked EVERY batch/entry/segment:
envelope keys == {data, sync_id}; entry keys == {add_segments, remove_segments, user_id}; no `userId`;
add keys == {group, key, name}; remove keys == {group, key} only; groups in the two valid values;
keys ⊆ contract catalog AND ⊆ directory; UUID v4; ops ≤ 50; batch sizes ≤ 100; topic + publisher
header. ~16,000 checks, all PASS → `CONTRACT_MATCH`. Emitted set: 54 distinct add keys, 25 remove keys.

## Doc-sync outcome (user preference)

User explicitly halted a Confluence page edit ("don't change the confluence contract"). The drafted
section went into the Obsidian ticket note
(`bruh-vault/Works/Tickets/DWH-5922 Update payload for polaris API contract.md`) under
`## Confluence Contract Sync Draft — 2026-08-31` with an explicit "page NOT modified, for manual
paste" note. Contract docs bumped to v2.1 (endpoint/topic corrected to `userSegmentSync`, verified
capture section added, version history entries). Historical 2026-08-20 capture annotated rather than
deleted. See `references/confluence-page-editing.md` for the wiki write-capability checks.
