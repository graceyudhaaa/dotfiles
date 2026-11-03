---
name: gmail-obsidian-transaction-automation
description: Use when syncing Gmail receipts to portable Obsidian notes.
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [gmail, imap, obsidian, finance, markdown, automation, standard-library]
    related_skills: [obsidian, google-workspace, test-driven-development]
---

# Portable Gmail-to-Obsidian Transaction Automation

Build and maintain small, portable scripts that import transaction emails from Gmail into an Obsidian Markdown note. Prefer a single Python 3 script using only the standard library when the user wants to move it between devices without package installation.

## Trigger

Use this skill when a user wants to regularly synchronize Gmail receipt/transaction messages into an Obsidian vault, parse counterparties, classify transactions, or schedule a portable daily updater.

## Core workflow

1. Inspect the existing vault note before writing code.
   - Resolve the concrete vault and note paths.
   - Preserve the existing table fields, identifiers, descriptions, and redaction conventions.
   - Count current rows and inspect representative outgoing, incoming, transfer, top-up, and foreign-exchange rows.
2. Establish the financial semantics before parsing.
   - Sender and recipient mean money sender and money recipient, never email metadata sender/recipient.
   - Encode account-direction rules explicitly, especially for transfers between the user's own accounts.
3. Use test-first development for parsing and classification.
   - Write tests for outgoing merchants, incoming transfers, foreign-exchange directions, family counterparties, deduplication, and Markdown rendering.
   - Run the tests once to confirm the new behavior fails for the expected reason before implementation.
   - Implement the smallest complete behavior, then run the full test suite.
4. Implement a portable standard-library path.
   - Use `imaplib`, `email`, `html.parser`, `argparse`, `pathlib`, `re`, `decimal`, and `unittest` only.
   - Use Gmail IMAP with an App Password rather than embedding credentials or requiring a third-party package.
   - Read credentials from environment variables or prompt securely; never store secrets in the script, note, or README.
5. Make daily reruns safe.
   - Search the full receipt label by default so missed daily runs can recover older receipts; allow a narrower query override.
   - Use Gmail's stable message identifier for deduplication. When using IMAP, fetch `X-GM-MSGID` and convert its decimal value to lowercase hexadecimal to match Gmail API-style IDs already in notes.
   - Merge existing rows with fetched rows, repair known fields, sort deterministically, and write only after successful parsing.
   - Provide `--dry-run` and a self-test mode.
6. Make the script movable.
   - Default the note path relative to the script only when the script is kept at the vault root.
   - Always provide `--note` so the script can be copied to another device or run against another vault without code edits.
   - Document Linux/macOS and PowerShell examples, Gmail IMAP/App Password setup, and scheduling options.
7. Verify the artifact and the edited note.
   - Run `py_compile`, self-tests, and unit tests with `python3 -S` to prove no installed package is required.
   - Parse the generated note back and assert row count, column count, no missing counterparties, valid categories, preserved Gmail IDs, and correct special-account directions.
   - Do not claim a live Gmail sync was tested unless credentials were actually supplied and the connection was exercised.

## Counterparty and category rules

Treat user-provided domain knowledge as a first-priority rule, not a vague hint. For the blu transaction workflow:

- Ordinary outgoing receipt: the user's blu account sends money to the parsed merchant/recipient.
- Incoming transfer: parsed money sender sends to the user's blu account.
- `Nominal Penjualan`: `bluValas account` sends to `Grace Yudha Satriawan (bluAccount)`.
- `Nominal Pembelian`: `Grace Yudha Satriawan (bluAccount)` sends to `bluValas account`.
- Family names supplied by the user take category priority over merchant/type rules. Match robustly against known variants (for example, Putut, Sri L./Sri Lestari, Dyah Ayu, and Aditya Yoga), but do not invent additional family relationships.
- Use conservative merchant categories such as `Family`, `Foreign Exchange`, `Food & Dining`, `Transport`, `Digital Services`, `Top-ups`, `Groceries`, `Transfers`, `Mobile & Telecom`, `Books & Stationery`, `Personal Care`, `Bank Fees`, and `Other`.
- Unknown or ambiguous counterparties belong in `Other`, not a guessed specific category.

## Markdown design

When adding classification to an existing transaction table:

- Add a clearly named `Category` column without moving or overwriting the description or Gmail message ID columns.
- Keep the source description and Gmail ID intact; classification is derived metadata.
- Preserve account-number redaction.
- Add a short note section documenting special foreign-exchange direction rules and the fact Gmail is read-only.
- Re-read or parse the complete generated note after writing it; a visually plausible table is not sufficient verification.

## Safety and portability

- Gmail read access only: do not modify, archive, label, delete, or send messages.
- Prefer App Passwords for a standalone standard-library IMAP script. Never copy credentials when moving the script; configure them separately on each device.
- Make all filesystem writes explicit and target the user-provided note path.
- Keep backups before destructive rewrites, especially when changing a large Markdown table.

## References

- `references/blu-transaction-rules.md` — validated account-direction, counterparty, category, and verification details from the blu receipt workflow.

## Pitfalls

- Do not confuse the email's `From`/`To` fields with the financial sender/recipient.
- Do not set both sides of every `bluValas` row to the foreign account: distinguish `Nominal Penjualan` from `Nominal Pembelian`; merchant purchases charged to the foreign-currency account still have the merchant as recipient.
- Do not use a short `newer_than:7d` query as the only sync source unless missed runs are acceptable; default to the full `Receipt` label and make the query configurable.
- Do not deduplicate only by subject, timestamp, or amount; those collide. Use the stable Gmail message identifier.
- Do not bulk-edit table columns by positional index without first confirming the exact Markdown schema. Verify that description and message-ID fields remain unchanged.
- Do not claim live Gmail success without credentials and a real connection test; local parser tests are not an IMAP integration test.
