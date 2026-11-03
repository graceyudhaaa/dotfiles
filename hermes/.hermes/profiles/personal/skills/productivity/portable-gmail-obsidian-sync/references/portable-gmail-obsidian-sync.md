# Portable Gmail-to-Obsidian sync reference

## Implementation checklist

1. Identify the exact note path, Markdown columns, source Gmail label, and existing ID format.
2. Use Python 3 standard-library modules only: `imaplib`, `email`, `html`, `argparse`, `pathlib`, `decimal`, and related built-ins.
3. Read `GMAIL_ADDRESS` and `GMAIL_APP_PASSWORD` from the environment; prompt for missing values without writing them to disk.
4. Connect with `imaplib.IMAP4_SSL`, select a read-only mailbox such as `[Gmail]/All Mail`, and search Gmail with `X-GM-RAW` (default `label:Receipt`).
5. Fetch `(X-GM-MSGID RFC822)`. Convert the decimal `X-GM-MSGID` to lowercase hexadecimal because existing Gmail API-style IDs may already be stored in that format.
6. Parse both `text/plain` and `text/html` bodies. Ignore attachments and redact account-number-like digit sequences before writing descriptions.
7. Detect incoming transfer wording before ordinary outgoing wording. Extract the financial sender; the recipient is the user’s blu account.
8. Detect `Nominal Penjualan` and `Nominal Pembelian` before ordinary merchant parsing:
   - Penjualan: `bluValas account` → `Grace Yudha Satriawan (bluAccount)`.
   - Pembelian: `Grace Yudha Satriawan (bluAccount)` → `bluValas account`.
9. Keep foreign-currency purchases distinct from FX. A dollar purchase mentioning `bluValas` and a merchant such as GitHub is still `bluValas account` → that merchant, not an FX self-transfer.
10. Merge fetched rows by stable message ID or a conservative fallback key. Repair existing `Not parsed` counterparties while merging.
11. Render deterministic month sections and summaries. Add `--dry-run`, `--self-test`, and an explicit `--note` path.
12. Verify row count, IDs, duplicates, missing counterparties, preserved descriptions, and FX directions before claiming success.

## Portability commands

When the script is colocated with the vault:

```text
vault/
  update_transaction_history.py
  Personal Finance/Receipt Transactions ...md
```

```bash
export GMAIL_ADDRESS='account@example.com'
export GMAIL_APP_PASSWORD='app-password'
python3 update_transaction_history.py --dry-run
python3 update_transaction_history.py
```

When the script is moved independently, always pass the target note:

```bash
python3 /path/to/update_transaction_history.py \
  --note '/path/to/vault/Personal Finance/Receipt Transactions.md' \
  --dry-run
```

## Pitfalls

- Do not use the RFC `Message-ID` alone for deduplication when the note contains Gmail API IDs.
- Do not default to only the last seven days if missed-run recovery matters; use a full label search and provide a narrower query option.
- Do not put an App Password in source code, command history, or a committed configuration file.
- Do not interpret “sender” and “recipient” as email metadata in financial notes.
- Do not classify every payment whose body mentions `bluValas` as FX; distinguish `Nominal Penjualan`/`Nominal Pembelian` from merchant payments.
- Do not claim live synchronization was verified when only parser tests ran; credentials are required for the live path.
