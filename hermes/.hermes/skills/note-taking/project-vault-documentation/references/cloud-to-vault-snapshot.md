# Cloud-to-vault snapshot workflow

Use this when copying a Google Sheet, Drive document, or other cloud-backed planning artifact into the Obsidian vault.

1. Resolve the concrete vault path and inspect filenames/content for an existing note with the same subject before writing.
2. Treat "move into the vault" as a copy unless the user explicitly requests deletion or relocation of the cloud source. Preserve the original cloud artifact and record its canonical URL.
3. If an existing note already contains related context, do not overwrite it with a raw export. Create a distinct snapshot note with a collision-safe name such as `Topic Q3 2026 - Google Sheet Copy.md`, and link back to the existing note with an Obsidian wikilink.
4. Copy the exact requested tab/range, not an inferred neighboring file. Include source spreadsheet/file name, tab name, source URL, snapshot scope, and a compact summary before the raw table.
5. Preserve all non-empty source rows and stable source row numbers. Normalize multiline cells for Markdown while escaping pipe characters; do not silently drop rows or columns.
6. Verify after writing: source URL is present, metadata identifies the tab, copied row count matches the live read, the final source row is present, and the note can be read back successfully.
7. Keep the snapshot explicitly labeled as a copy; the cloud source remains authoritative unless the user says otherwise.
