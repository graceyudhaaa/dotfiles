# Receipt Reconciliation Patterns

## Validated source pattern

The July–August 2026 receipt ledger used 215 rows: 131 July and 84 August. Month-scoped Gmail searches with pagination returned the same counts. Recomputed IDR and USD totals matched the ledger summaries. Message IDs were compared, and selected full-message checks confirmed date, amount, direction, sender, receiver, and description.

## Observed categorization conventions

- Food & Dining: meals, snacks, warteg, restaurants, coffee, and prepared food.
- Family: recurring transfers to known family recipients; some family-related incoming transfers.
- Transfers: self-to-self incoming transfers.
- Foreign Exchange: bluValas currency movements.
- Digital Services: GitHub, Netflix, YouTube, Getcontact, and DeepSeek.
- Top-ups: Flazz, GoPayID, and ShopeePay Topup.
- Transport: TransJakarta and Gojek.
- Groceries: Indomaret and FamilyMart.
- Mobile & Telecom: pulsa.
- Books & Stationery: Gramedia.
- Personal Care: barbershop.
- Bank Fees: bank transaction containing an admin fee.
- Housing → Rent: rent payments, such as the payment to WALUYO HARJONO.
- Other: only unresolved or intentionally miscellaneous transactions.

## Review candidates

Food-like merchants recorded as Other should be surfaced for user review rather than silently changed: CILOR BOS 3, Bakoel ambu, DCREPESHALTE, TAROBUN, telor gulung, and KK JKT.RAFFLESJND. JUMPSTART was consistently Other in the source and requires an explicit user decision before changing.

## Safety and scope

Keep the personal Gmail connection read-only. Do not preserve account numbers, OAuth data, credentials, or unnecessary message body content. Create a separate reference note when the user asks to correct categories; leave the source ledger unchanged unless correction is explicitly requested.
