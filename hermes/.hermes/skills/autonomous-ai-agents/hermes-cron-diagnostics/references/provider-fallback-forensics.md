# Provider-fallback forensics

A failed scheduled receipt-import execution demonstrated the correlation pattern to preserve:

- The durable job ID appeared in the scheduler and execution store, while the failed firing had its own execution/session identifier.
- The primary provider first returned a project token-per-minute rate-limit error.
- Hermes activated a configured fallback provider; that provider then returned connection errors.
- A final fallback provider also failed all three retries, after which the scheduler recorded `KeyboardInterrupt` and the request dump recorded `max_retries_exhausted`.

Diagnosis should therefore report the causal sequence, not just the final exception. Check rotated agent/error logs when the active log no longer contains the execution timestamp. Request dumps can confirm the final provider and retry exhaustion, but must be treated as sensitive: redact authorization values, tokens, account numbers, and any raw message content before quoting them.

Do not infer that receipt files changed merely because the job started. Confirm whether Gmail search, writes, verification, and atomic checkpoint update were reached. For an incremental import, the prior checkpoint should remain authoritative after an unverified failure.
