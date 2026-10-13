---
name: llm-batch-json-contracts
description: "Use when LLM batch classification parses JSON arrays."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [llm, batch, json, classification, cardinality, structured-output, alignment, prompt-contract]
    related_skills: [systematic-debugging, test-driven-development, project-reconnaissance]
---

# LLM Batch JSON Contracts

## When to use

Building or debugging services that send batches of text to an LLM and parse a
JSON-array response with one object per input item: review classification,
annotation, tagging, extraction. Applies whenever a strict "one result per
input item" cardinality contract exists — or silently doesn't.

## The core principle

A batch payload is only as good as its per-item identifier. If the payload is
bare newline-joined text, the model must GUESS how many items there are, and
positional `zip` alignment silently mislabels or drops rows whenever the model
counts or orders lines differently. Make every payload line self-identifying.

## Contract design checklist

1. **Define the payload line format explicitly and assert it in tests.**
   Index-prefixed lines are the proven pattern: `[0] review one\n[1] review two`.
   The model sees the count directly and can echo it back. Assert the exact
   payload string in tests — the payload format is part of the contract.
2. **Require the identifier in the response.** Every output object carries
   `"index": <int>` matching the input line, so alignment is by identifier,
   never by position. This survives models that reorder or mis-count.
3. **Validate in order:** response is a list → cardinality matches the batch →
   every element is a dict → every dict has a unique integer index → every
   expected index is present. Fail with actionable messages naming batch i/n
   and expected/got counts.
4. **Keep the strict cardinality guard even after index alignment.** It
   converts silent data loss into a loud, debuggable failure. If the model
   returns fewer indexed results, a bounded single retry containing only the
   missing indexed lines can recover transient omissions; merge only unique
   expected indexes and retain the hard failure when recovery is incomplete.
5. **Check prompt-vs-code consistency.** Prompts often document an indexed
   input format (`[0]`, `[1]`, ...) that the calling code never sends. Read the
   prompt's example input/output and make the code send exactly that shape —
   especially after a provider switch (e.g. Nova → Gemini), which can change
   line-counting behavior and surface the latent bug.

## Debugging pitfalls

- **Preprocessing can hide the bug locally.** Text cleaning that collapses
  whitespace (e.g. `' '.join(text.split())`) removes embedded newlines before
  the model sees them, so a local DataFrame with multi-line review text
  produces a clean payload and the repro passes spuriously. The failing loop
  must exercise the actual mismatch mode (model returns more/fewer results
  than the batch), not the sanitized local input.
- **Fakes must model the real contract.** A fake LLM must parse the payload
  format the code ACTUALLY sends (including index prefixes) and mimic the
  failure mode being chased. Verify the regression test goes RED against the
  ORIGINAL code before trusting it.
- **A hardening commit that adds strict validation often EXPOSES a latent
  alignment bug rather than causing it.** Before the check, `zip()` truncated
  extras silently; after, the same model behavior fails loudly. Diagnose the
  payload contract, not the check.
- **"Sudden" production failures in LLM batch code are usually
  model-behavior variance surfacing a previously-silent contract violation.**
  Check what changed (provider switch, hardening commit) and whether the
  cardinality check was ever exercised against the live model.

## Reference

See `references/batch-cardinality-incident.md` for the playstore-review
incident: exact error, two-layer root cause, the indexed-payload /
index-alignment fix, and RED→GREEN verification.
