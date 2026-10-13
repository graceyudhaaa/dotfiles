---
name: receipt-gmail-to-obsidian
description: "Use when importing blu Gmail receipts into Obsidian."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux]
metadata:
  hermes:
    tags: [gmail, receipts, personal-finance, obsidian, csv, bases]
---

# Gmail Receipt Processing to Obsidian

## When to Use

Use this skill when importing a new month of blu receipt emails into the personal-finance Obsidian vault, rebuilding the normalized dataset/dashboard, or recording uncertain categories for manual review.

## Purpose

Repeatably import blu receipt emails from the isolated personal Gmail connection into the Obsidian personal-finance vault. Produce monthly Markdown, individual transaction notes, normalized CSV data, categorization references, and an interactive Bases dashboard.

## Safety and scope

- Use only the personal Google Workspace connection; never alter the work connection.
- Gmail access is read-only. Do not send, label, archive, or modify messages.
- Never persist OAuth codes, tokens, passwords, client secrets, or connection strings. Redact account numbers in durable notes.
- Preserve the original combined/archive transaction file.
- Keep IDR and USD amounts separate; never invent an exchange rate.
- When a category is uncertain, use `Other` temporarily and add the transaction to the general categorization reference's manual review queue. Do not guess from a superficially similar merchant.

## Workflow

0. Read `Personal Finance/Data/Receipt Sync Checkpoint.json` when running an incremental sync. Also scan the normalized CSV and transaction-note frontmatter for existing `gmail_message` IDs. Search from the checkpoint date inclusively (or a small overlap window), then deduplicate by Gmail message ID before creating or updating any note. After a verified sync, update the checkpoint atomically with the completed timestamp and newest transaction date. This makes scheduled and manual catch-up runs safe to repeat.
1. Resolve the concrete vault path (`/home/grace_yudha/bruh-vault`) and inspect existing monthly files, normalized CSV, dashboard, Bases configuration, and general categorization reference.
2. Search the personal Gmail receipt sender (`receipts@blubybcadigital.id`) with an explicit month-bounded query. Use pagination until all results are collected. Validate message header dates locally because Gmail date operators can include boundary-day messages.
3. Fetch the full content of every message in batches. Deduplicate by Gmail message ID and keep only messages whose local transaction date is in the requested month.
4. Parse date, time, amount, currency, direction, sender, recipient, merchant, description, and Gmail message ID. Prefer the receipt's total paid amount for payment receipts; use nominal transfer/purchase/sale amounts when no total exists. Preserve incoming transfers as incoming rather than treating them as spending.
5. Categorize using the general reference and established conventions: Food & Dining for meals/coffee/snacks, Housing → Rent, Giving & Donations → Catholic Mass Offertory, Transfers for self-to-self transfers, Family for known family transfers, Foreign Exchange for bluValas conversions, Digital Services for GitHub/Netflix/YouTube/Getcontact, Groceries for Indomaret/FamilyMart, Transport for TransJakarta/Gojek, Top-ups for Flazz/ShopeePay/GoPay, Books & Stationery for Gramedia, and Other only after review.
6. Write individual notes under `Personal Finance/Receipt Transactions/YYYY-MM/`, with YAML properties for all normalized fields. Write the readable monthly file `Personal Finance/Receipt Transactions YYYY-MM.md` with summary totals and a transaction table. Do not delete the source/archive file.
7. Append the month to the normalized CSV, retaining the canonical header: `date,time,month,amount,currency,direction,sender,recipient,merchant,category,comment,gmail_message,description`. Keep both the legacy complete CSV filename and any clearer date-range filename synchronized if both exist.
8. Create/update `Receipt Categorization Reference YYYY-MM.md` with category counts, receiver mappings, and an explicit review section for every uncertain `Other` entry. Update `Receipt General Categorization Reference.md` with a month-specific manual review queue and link to the month reference.
9. Update the dashboard Mermaid aggregates for all available months and embed `Receipt Transactions.base`. Update Bases folder filters whenever a new monthly transaction-note folder is added. Bases provides interactive filtering; Mermaid charts are static snapshots regenerated from the normalized CSV.
10. Verify mechanically: Gmail result count equals fetched/deduplicated row count; monthly note count equals individual note count; normalized CSV count equals the sum of all monthly counts; totals by month/currency/direction match the generated summaries; every changed note and dashboard file can be read back; no secrets are present.

## Manual review protocol

For each uncertain transaction, record merchant, count, current `Other` category, and a concrete question in the general reference. After the user identifies it, update the individual note, monthly Markdown row, normalized CSV, month reference, and general mapping together. Recompute dashboard aggregates after category changes.

## Common pitfalls

- Do not trust a Gmail search page's apparent total without following `next_page_token`.
- Do not use nonexistent folder paths in `.base`; monthly notes live directly under `Personal Finance/Receipt Transactions/YYYY-MM/`.
- Do not classify every USD transaction as Foreign Exchange: USD GitHub or other service charges remain Digital Services; only bluValas conversion receipts are Foreign Exchange.
- Do not claim charts respond to Bases filters. Bases filters update the table; Mermaid charts must be regenerated when data changes.
- Keep account numbers and authorization values redacted.
