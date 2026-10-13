# Cross-Month Receipt Table Verification

Use this reference when a receipt ledger has monthly Markdown tables that need comment/category corrections.

## Procedure

1. Treat the transaction ledger as canonical and read every monthly header before editing.
2. Normalize each monthly table to the same schema. If one period lacks `Comment`, add it and ensure every row has an explicit empty comment field; do not leave mixed row widths.
3. Apply confirmed merchant aliases and semantic comments without changing date, amount, direction, sender, receiver, description, or message ID.
4. Reparse the corrected ledger programmatically and regenerate sender→receiver mappings, receiver indexes, sender aggregates, category definitions, and review lists from the rows. Do not hand-edit dependent counts.
5. Verify each month’s row count, total row count, field count, category counts, and corrected mappings. Remove corrected items from unresolved review lists.

## Confirmed examples

- `KK JKT.RAFFLESJND` confirmed by the user as Kopi Kenangan → `Food & Dining → Coffee`.
- Rent → `Housing → Rent`.
- Catholic Mass collection/offertory → `Giving & Donations → Catholic Mass Offertory`.
- Repayment to a friend for food initially paid by that friend → `Food & Dining → Shared Meal Reimbursement`.

Keep genuinely unidentified merchants or person-to-person payments in `Other` until their purpose is confirmed.