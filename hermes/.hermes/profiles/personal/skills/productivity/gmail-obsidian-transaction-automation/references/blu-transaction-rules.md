# Validated blu transaction rules

Source workflow: Gmail messages with the `Receipt` label are imported into an Obsidian Markdown transaction table.

## Financial counterparty semantics

- Sender and recipient are financial counterparties, not email `From` and `To` fields.
- Ordinary outgoing receipts: `Grace Yudha Satriawan (bluAccount)` sends to the merchant or named recipient.
- Incoming transfers: the parsed named sender sends to `Grace Yudha Satriawan (bluAccount)`.

## Foreign exchange

For rows whose receipt description contains the exact transaction phrase:

- `Nominal Penjualan`: `bluValas account` → `Grace Yudha Satriawan (bluAccount)`.
- `Nominal Pembelian`: `Grace Yudha Satriawan (bluAccount)` → `bluValas account`.

Do not apply the both-sides-foreign-account rule indiscriminately. A foreign-currency purchase such as GitHub or DeepSeek is still a merchant payment: the foreign account is the money sender and the merchant is the money recipient.

## Family classification

The user identified these family counterparties:

- Putut S. / `PUTUT SUBYANTORO`
- Sri L. / `SRI LESTARI`
- Dyah Ayu / `DYAH AYU KARTIKA PUT`
- Aditya Yoga / `ADITYA YOGA...`

Family matching has priority over merchant and transaction-type categories and applies whether the person sends or receives money. Do not infer additional family relationships from names not supplied by the user.

## Validated category set

`Family`, `Foreign Exchange`, `Food & Dining`, `Transport`, `Digital Services`, `Top-ups`, `Groceries`, `Transfers`, `Mobile & Telecom`, `Books & Stationery`, `Personal Care`, `Bank Fees`, and `Other`.

Unknown or ambiguous counterparties should remain `Other` rather than being guessed.

## Verification baseline

The initial vault note contained 215 transaction rows. After classification, the validated distribution was:

- Food & Dining: 104
- Family: 28
- Top-ups: 13
- Digital Services: 9
- Foreign Exchange: 7
- Transport: 6
- Groceries: 6
- Transfers: 4
- Other: 34
- Mobile & Telecom: 1
- Books & Stationery: 1
- Personal Care: 1
- Bank Fees: 1

A future updater should parse the generated note back and verify row count, category presence, no missing counterparties, preserved Gmail IDs, and the foreign-exchange direction rules.
