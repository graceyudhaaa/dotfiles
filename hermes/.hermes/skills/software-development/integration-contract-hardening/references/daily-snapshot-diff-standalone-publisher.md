# Daily Snapshot Diff and Standalone Publisher Recipe

Use this recipe when a batch/event publisher must compare today’s state with yesterday’s state and send only mutations.

## Contract-first normalization

1. Identify the stable entity key (for example, `user_id` plus category when one entity can appear in multiple categories). Reject duplicate keys in either snapshot.
2. Normalize raw categories, IDs, and state values before comparison. Some producers encode purchase history as binary values while others emit non-negative purchase counts; define `0` as the negative state and `>0` as the positive state when the schema is count-backed. Treat CSV string forms consistently, and reject missing, negative, or malformed values rather than silently coercing them.
3. Derive canonical segment objects from each row independently. Compare canonical keys, not raw CSV rows, because timestamps, auxiliary features, and unrelated columns can change without being part of the event contract.
4. Use the union of current and previous identities when the downstream store must not retain stale state. If previous-only identities are intentionally out of scope, document and test that policy instead of silently dropping them.

## Mutation semantics

- Emit no record for an unchanged identity.
- For a state change, additions use the current segment metadata and removals use the previous segment group/key.
- For a binary positive/negative pair:
  - `0 -> 1`: add the positive key and remove the negative key.
  - `1 -> 0`: add the negative key and remove the positive key.
  - equal values: emit neither transition.
- Do not invent a negative key for a catalog field that has no supported negative state. Compare those fields using only catalog-supported keys.
- Omit empty mutation records before batching; otherwise a publisher can send large numbers of no-op user events.
- Validate the final envelope against the authoritative wire contract, including field naming and whether removals are objects or strings. Do not let an older local test/model silently define the contract.

## Input and execution boundary

Expose explicit current and previous input paths for local runs and orchestration. Date-derived defaults are useful, but a sender that requires historical comparison must not silently load only today’s file. Keep loading/comparison/payload construction pure and separate from publishing.

A standalone job should:

- run as `python send_to_publisher.py --help` from its own directory;
- avoid imports through the repository package root or sibling project modules;
- lazy-import the optional transport client inside the publish function;
- make offline comparison and tests work without the transport package or network;
- use a fake transport client for boundary tests.

## Verification pattern

Use small fixtures for unit tests, then one offline run against representative large snapshots. Report both separately. The offline run should recompute row counts, current-only/previous-only identities, changed identities, and transition counts; never hard-code observed counts as assertions for production data. Verify every emitted key against the authoritative catalog and scan for invented negative keys.

For direct execution, test both `importlib.util.spec_from_file_location(...)` and a subprocess invocation from the job directory. A successful package-root test alone does not prove standalone execution.
