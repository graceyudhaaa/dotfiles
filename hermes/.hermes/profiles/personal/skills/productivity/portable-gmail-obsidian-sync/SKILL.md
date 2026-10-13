---
name: portable-gmail-obsidian-sync
description: Use when syncing Gmail receipts into Obsidian.
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [gmail, imap, obsidian, markdown, finance, portability]
    related_skills: [obsidian, google-workspace, himalaya]
---

# Portable Gmail-to-Obsidian synchronization

Use this skill when a user wants a repeatable, portable script that reads Gmail receipt emails and updates a local Obsidian Markdown transaction history.

## Core workflow

1. Inspect the target note before writing. Confirm the Markdown table columns, source Gmail label, existing message-ID format, and the user’s definitions of sender and recipient.
2. Prefer a standalone Python 3 script using only the standard library when portability and “no additional package” are requirements. Gmail IMAP is the practical standard-library transport.
3. Keep Gmail credentials out of source files. Accept `GMAIL_ADDRESS` and `GMAIL_APP_PASSWORD` environment variables, with an interactive password prompt as a fallback. Explain that Gmail IMAP and an App Password are required.
4. Accept an explicit `--note` path. A script-relative default is convenient when colocated with the vault, but must not be the only way to select the note on another device.
5. Make the updater idempotent. Fetch a stable Gmail message identifier and compare it with existing note IDs before appending. Use a full `label:Receipt` query by default so missed daily runs can be recovered; allow a narrower query override.
6. Include `--dry-run` and run it before the first write on a new device. Never modify Gmail messages or labels.
7. Update the existing note in a deterministic order and preserve the original email description, amount, date, direction, and message ID. Recalculate summaries only from parsed rows.
8. Add parser self-tests for an ordinary outgoing receipt, an incoming transfer, and each foreign-exchange direction. Verify the script with standard-library-only execution (`python3 -S`) and tests.

## Financial counterparty rules

“Money sender” and “Money recipient” refer to the people or accounts moving money, never the email sender or email recipient.

For blu foreign exchange:

- `Nominal Penjualan`: money sender is `bluValas account`; money recipient is `Grace Yudha Satriawan (bluAccount)`.
- `Nominal Pembelian`: money sender is `Grace Yudha Satriawan (bluAccount)`; money recipient is `bluValas account`.

Do not confuse foreign-exchange rows with ordinary purchases paid from the foreign-currency account. A receipt such as a dollar payment to GitHub or DeepSeek remains an outgoing purchase whose recipient is the merchant.

## Gmail IMAP identity handling

Gmail API-style message IDs in existing Markdown notes commonly appear as lowercase hexadecimal strings. When using IMAP, request `X-GM-MSGID` along with the message, convert its decimal value to lowercase hexadecimal, and use that normalized value for deduplication. Do not rely only on the RFC `Message-ID` header, because it may not match IDs already stored in the note.

## Safety and verification

- Never embed an App Password in the script.
- Never silently overwrite a note if parsing fails globally; skip and report unrecognized messages, then write only after the fetch/merge step completes.
- Validate that only intended table columns change when repairing an existing note.
- Verify row count, duplicate count, missing-counterparty count, and FX direction after an update.
- Report when live Gmail synchronization was not run because credentials were unavailable; do not claim a successful live sync based only on local tests.

See `references/portable-gmail-obsidian-sync.md` for the implementation checklist, IMAP details, and portability commands.
