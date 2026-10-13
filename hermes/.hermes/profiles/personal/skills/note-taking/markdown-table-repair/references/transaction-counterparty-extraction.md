# Transaction Counterparty Extraction

## Tested receipt patterns

For a receipt table with `Date | Time | Amount | Transaction type | Money sender | Money recipient | Description | Source ID`:

- Incoming rows generally need the money sender. After the amount, an optional quoted category is followed by the sender name and a bank marker such as `BCA`, `MANDIRI`, `BANK SAQU INDONESIA`, or `BANK RAKYAT`. Capture the name before the bank marker.
- Outgoing rows generally need the money recipient. After the user's own `bluAccount`, `bluSpending`, or `bluValas` label, capture the transfer recipient or merchant until bank/card/receipt boilerplate such as `BCA`, `MANDIRI`, `bluVirtual Card`, `Nominal`, `Nominal Tagihan`, `Biaya`, or an account-number redaction.
- Currency conversion descriptions may not contain a person or merchant. A statement label such as `bluValas` is a defensible counterparty only when the receipt explicitly identifies the conversion service.
- Preserve statement descriptors when they include location text or payment-rail labels; do not silently turn them into a cleaner but unsupported legal name.

## Validation checklist

1. Count transaction rows before and after.
2. Confirm incoming/outgoing values remain unchanged.
3. Confirm descriptions and source IDs are byte-equivalent after trimming table-cell whitespace.
4. Confirm the missing-field placeholder is absent from data rows.
5. Compare the backup and edited table field-by-field, allowing differences only in sender/recipient columns.
6. Inspect representative incoming, outgoing transfer, merchant, card, and currency-conversion rows.

## Indexing warning

If using `line.strip("|").split("|")`, indexes are usually: `3=type`, `4=sender`, `5=recipient`, `6=description`. If using raw `line.split("|")`, the leading empty element shifts these indexes by one. Never mix the two conventions in the write phase.