# Foreign-Exchange Counterparty Rules

Use these rules for bluValas currency-conversion rows in transaction tables.

## Direction

Classify from the receipt description, not from the generic `outgoing` transaction type:

- `Nominal Penjualan`: money sender is `bluValas account`; money recipient is `Grace Yudha Satriawan (bluAccount)`.
- `Nominal Pembelian`: money sender is `Grace Yudha Satriawan (bluAccount)`; money recipient is `bluValas account`.

Both accounts belong to the user; these are internal foreign-exchange movements.

## Do not over-apply

A receipt can mention `bluValas` because a merchant purchase was charged to the foreign-currency account. That is not necessarily an FX conversion. For ordinary purchases, keep the actual merchant/service as the money recipient; apply the two-sided account mapping only when the description explicitly says `Nominal Penjualan` or `Nominal Pembelian`.

## Verification

After editing, enumerate all rows containing `Nominal Penjualan` or `Nominal Pembelian` and assert the sender/recipient pair matches the rule. Confirm row count, descriptions, amounts, transaction types, and source IDs are unchanged, and confirm no placeholder such as `Not parsed` remains in data rows.
