---
name: personal-finance-receipt-reconciliation
description: "Use when reconciling Gmail receipts with vault transactions."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [personal-finance, gmail, receipts, obsidian, reconciliation, categorization]
---

# Personal Finance Receipt Reconciliation

## Purpose

Reconcile read-only Gmail receipt notifications against an Obsidian transaction note, preserve the user's sender/receiver categorization conventions, and produce a separate reference note for correction without altering the source ledger unless explicitly requested.

## Trigger conditions

Use when the user asks to check Gmail receipt transactions saved in the vault, learn or preserve personal sender/receiver categorization conventions, create a categorization reference, identify likely classification errors, or decide where recurring payments such as rent belong.

## Workflow

1. Resolve and read the exact vault note path. Treat the source ledger as read-only unless the user explicitly asks for corrections.
2. Parse every transaction row programmatically. Count rows by month, category, direction, currency, and sender/receiver; do not rely on visual sampling or mental arithmetic.
3. When the user explicitly confirms a category correction, apply it consistently to every affected artifact: normalized CSV, individual-note frontmatter, monthly report rows and summaries, month categorization reference, and general mapping/reference. Match by stable `gmail_message` ID where possible, and normalize recipient variants (for example, masked/truncated names and `PUTUT SUBYANTO` versus `PUTUT SUBYANTORO`) before deciding the affected set. Remove obsolete manual-review comments for rows whose classification has been resolved, but preserve unrelated review candidates.
4. Treat monthly reports as format variants rather than assuming one schema: older reports may use a nine-column ledger table while newer reports may use wikilinks to notes. Update the category field by row identity/linked Gmail ID and recompute summary/category aggregates from the normalized rows. Do not rely on recipient text appearing in the newer report's merchant-link column.
3. Query Gmail using the isolated personal, read-only account and the exact `Receipt` label plus date boundaries. Use month-scoped searches and pagination; verify the retrieved message count against the ledger row count.
4. Compare Gmail message IDs with ledger message IDs. For suspicious rows, retrieve full message bodies and verify date, amount, direction, sender, receiver, and transaction description. Keep source identifiers and account numbers redacted in durable notes.
5. Recalculate summary totals from parsed rows and compare them to the note's stated totals. Report extraction correctness separately from category correctness.
6. Build a separate reference note containing coverage, sender→receiver→category mappings, counts, receiver and sender indexes, category definitions, and a `REVIEW` marker for ambiguous or likely miscategorized mappings. Link it back to the source ledger with an exact Obsidian wikilink.
7. Preserve the user's observed conventions, even when they differ from generic budgeting advice. Recurring family transfers may be `Family`, self-incoming transfers may be `Transfers`, and ambiguous person-to-person payments may be `Other`.
8. Use dedicated top-level categories for semantically stable expenses. Rent should be `Housing → Rent`, not `Other → Rent`; `Other` is a fallback for transactions that do not fit a defined category.
9. Do not silently change the original ledger or infer that a suspicious category is definitely wrong. Label candidates for review and explain the evidence.
10. Read back any newly created reference note and verify its row count, links, and section structure before reporting completion.

## Categorization principles

- Prefer a stable semantic category over merchant-based `Other` when the transaction purpose is known.
- Keep subcategories under the appropriate top-level category: `Housing → Rent`, `Transport → Transit top-up`, and similar structures.
- Use sender/receiver identity and transaction description together; neither alone is always sufficient.
- Distinguish account movement from spending: self-transfers and currency conversion are not ordinary expenses.
- Treat incoming money according to its purpose when known; otherwise retain a transfer/income classification rather than forcing it into spending.
- Mark food-like merchants currently stored as `Other` for user review instead of automatically rewriting them.

## Common pitfalls

- Calling a ledger correct after checking only a few rows; verify counts, IDs, and totals programmatically.
- Updating only the CSV or only the note frontmatter after a user-approved category correction; all derived reports and categorization references must be synchronized.
- Matching only an exact recipient spelling; account/receipt data can contain masked, truncated, or inconsistent recipient variants.
- Searching newer report rows by recipient text when the report stores a wikilink; use the Gmail ID embedded in the linked note path.
- Recomputing a report's summary without checking that the row-level category and category-summary table agree.
- Treating `Other` as the correct permanent category merely because a subcategory exists beneath it.
- Flattening a useful subcategory such as `Rent` and losing the distinction between housing and miscellaneous spending.
- Mixing sender and receiver roles for incoming transfers or foreign-exchange rows.
- Rewriting the source ledger when the user only requested a reference document.
- Presenting plausible category corrections as confirmed user intent.
- Omitting pagination when Gmail returns only the first page.
- Persisting account numbers, tokens, or other sensitive Gmail content in the vault.

## Supporting reference

See `references/receipt-reconciliation-patterns.md` for the validated July–August 2026 reconciliation pattern, category conventions, and review candidates. This is a reusable reference, not a claim that future ledgers have the same counts.

## Verification checklist

- [ ] Exact source note read.
- [ ] Gmail search scoped to the requested label and dates.
- [ ] All Gmail pages retrieved and counts match ledger rows.
- [ ] Message IDs compared.
- [ ] Summary totals recomputed from rows.
- [ ] Suspicious rows checked against full Gmail content.
- [ ] Extraction correctness separated from categorization judgment.
- [ ] Reference note created separately and linked to source.
- [ ] Original ledger left unchanged unless explicitly authorized.
- [ ] Changed reference note read back and verified.
