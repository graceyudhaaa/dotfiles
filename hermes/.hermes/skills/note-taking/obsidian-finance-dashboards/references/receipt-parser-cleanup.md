# Receipt parser cleanup and DataviewJS notes

## Parser cleanup pattern

Receipt emails often expose a display descriptor rather than a clean recipient. The descriptor can concatenate merchant name, city, bank name, account digits, admin-fee text, and rewards text. Keep the complete raw receipt body/description and Gmail message ID as provenance, but normalize display fields separately.

For a repair:

1. Read the structured note frontmatter and identify the affected month.
2. Strip bank-account, `BCA`, `MANDIRI`, `BPJS`, `Biaya Admin`, and `bluRewards` suffixes from person/payment display fields.
3. Apply deterministic merchant mappings for recurring concatenated descriptors (`jagocoffee.com` → `Jago Coffee`, `Flazz...` → `Flazz`, etc.). Do not infer an uncertain category solely from cleanup.
4. Update `sender`, `recipient`, and `merchant` in individual notes, then rebuild the normalized CSV, monthly report, and categorization reference from those notes.
5. Verify that monthly note count, report row count, and CSV row count agree, and scan display fields for residual bank-detail artifacts.

## DataviewJS implementation

When explicitly requested, install/build Dataview, add it to the vault community-plugin allowlist, and verify the plugin root contains `manifest.json` and the built `main.js`. A live dashboard should query individual transaction notes, not a CSV, and should expose filters for month, currency, direction, and category. Keep IDR and USD summaries/charts separate. Reload Obsidian after plugin installation if the current process has not reloaded the plugin.
