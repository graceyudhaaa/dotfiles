# Integration-limit and throttling documentation pattern

Use this reference when a downstream service team adds a limit or traffic-management requirement to an integration contract.

## Required content

- State the scope precisely: per user, per mutation record, per request, or per message.
- Define the operation count. For segment sync, count both `add_segments` and `remove_segments` entries unless the service explicitly says otherwise.
- Give a deterministic chunking example. A 50-operation per-user limit means 60 operations become chunks of 50 and 10.
- Preserve the user ID and operation semantics in every chunk. Do not describe chunking as ordinary user-count batching.
- Document whether chunks are entries in one request or separate requests/messages. If the requester did not specify this, record it as an open implementation decision.
- Describe inter-batch delay as throttling, separately from retry backoff. The delay should be configurable and its unit/default should remain TBD until confirmed.
- Keep the requirement marked requested/planned until code, focused tests, and staging behavior verify it.

## Verification checklist

- [ ] Publisher contract includes the per-user operation limit.
- [ ] End-to-end/subscriber contract includes the downstream constraint.
- [ ] Ticket or project note records source team, date, and implementation status.
- [ ] Additions and removals are both included in the operation count.
- [ ] Oversized users are split deterministically without losing or duplicating operations.
- [ ] Inter-batch delay is configurable and distinct from retry delay.
- [ ] Retry behavior and ordering across chunks are explicitly addressed.
- [ ] Focused tests and staging validation are separate from documentation evidence.
- [ ] All changed notes were read back and links/headings remain valid.
