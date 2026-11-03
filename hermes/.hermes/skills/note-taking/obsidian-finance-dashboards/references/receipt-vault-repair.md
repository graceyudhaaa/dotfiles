# Receipt vault repair reference

Use this when an existing Obsidian receipt vault has drift between transaction notes, normalized CSV data, monthly reports, and Bases/dashboard views.

## Canonical-source repair

1. Treat valid individual transaction-note frontmatter as the live source; treat CSV and reports as derived outputs.
2. Audit note count, CSV count, unique `gmail_message` IDs, `month` values, and monthly report table rows independently.
3. Remove only placeholder notes explicitly marked as erroneous/superseded; preserve valid notes and archive snapshots.
4. Rebuild the normalized CSV from valid notes, deduplicating by `gmail_message` and retaining numeric amounts, currencies, directions, and descriptions.
5. Regenerate each affected `YYYY-MM` report rather than retaining stale incremental append sections.
6. Update Bases scopes for every represented month and keep dashboard note discovery dynamic.
7. Verify exact ID-set equality, `month == date[:7]`, monthly counts, and currency/direction totals. Never combine IDR and USD without an exchange rate.
