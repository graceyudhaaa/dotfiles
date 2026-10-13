---
name: markdown-table-repair
description: "Use when repairing structured Markdown tables in vaults."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [Obsidian, Markdown, tables, data-extraction, validation, finance]
    related_skills: [obsidian]
---

# Structured Markdown Table Repair

Use this skill when a Markdown note contains a structured table whose fields were not parsed, were assigned to the wrong semantic role, or need a controlled bulk correction. This includes transaction ledgers, imports from email receipts, inventories, and other notes where source text is preserved in a description column.

## Core principles

- Resolve the vault to a concrete absolute path before using file tools. Do not assume the fallback vault path when the user has supplied another one.
- Distinguish semantic fields before editing. In transaction data, “sender” and “recipient” mean the money sender and money recipient—not the email sender and email recipient.
- Treat the source description as evidence. Extract names, merchants, services, or account labels from it, but do not invent a counterparty that the source does not support.
- Preserve source descriptions, dates, amounts, direction, message IDs, redactions, summaries, and headings unless the user explicitly asks for those to change.
- For bulk edits, make a recoverable backup, preview the proposed mappings, apply only the intended columns, and verify the result programmatically.

## Workflow

1. Resolve and confirm the target note path. Read the note before editing; search for the placeholder or malformed values across the relevant vault folder.
2. Identify the table schema from its header. Do not rely on visual alignment or guessed indexes.
3. Normalize each row into fields for parsing, but preserve the original row text for the eventual edit. For a pipe-delimited row beginning with `|`, strip only the boundary pipes before splitting; then indexes are typically `0=date`, `1=time`, `2=amount`, `3=transaction type`, `4=sender`, `5=recipient`, `6=description`, `7=source ID`.
4. Build a dry-run mapping from the description to the missing field. Separate incoming and outgoing logic. For transfers, stop a name at a recognized bank/institution marker. For merchant/card payments, stop before card metadata, “Nominal”, “Nominal Tagihan”, “Biaya”, or similar receipt boilerplate. Preserve ellipses and redaction markers exactly.
5. Review suspicious mappings before writing. Currency-conversion rows may use a service/account label such as `bluValas`; card rows may identify a merchant rather than a person. If evidence is insufficient, leave the field unresolved rather than guessing.
6. Back up the original note outside the vault or in a clearly temporary location before a bulk rewrite.
7. Apply changes only to the intended sender/recipient cells. Never replace the description with the extracted value. Avoid rewriting the whole document when a column-only transformation is possible.
8. Verify all acceptance criteria: row count unchanged; transaction types remain valid; descriptions and source IDs are unchanged; no target placeholder remains in data rows; and only the intended columns differ from the backup.
9. Report the exact note path, number of rows changed, what was inferred, and any values intentionally left unresolved.

## Common pitfalls

- A leading pipe changes indexes if it is not removed before splitting. Conversely, using raw `line.split("|")` introduces an empty first field; choose one representation and map indexes explicitly.
- A bulk script can silently overwrite the description or transaction-type column while appearing to produce plausible output. Always inspect representative rows from both directions and compare non-target columns to the backup.
- “Incoming” and “outgoing” determine which side is missing: incoming usually needs a money sender; outgoing usually needs a money recipient. Do not copy the account holder into both fields.
- Email metadata is not transaction-party data. Use receipt content and direction, not the Gmail `from`/`to` fields, to populate money-party columns.
- Merchant descriptors may contain locations, payment rails, or card labels. Retain the statement descriptor when a clean legal counterparty name cannot be established, and disclose that choice.

## Supporting reference

See `references/transaction-counterparty-extraction.md` for tested receipt-pattern guidance and validation checks.
