---
name: obsidian-finance-dashboards
description: "Use for Obsidian finance dashboards and charts."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [obsidian, personal-finance, dashboards, charts, csv]
    related_skills: [obsidian]
---

# Obsidian Finance Dashboards

## Purpose

Build reliable, readable Obsidian dashboards from transaction records. Preserve original human-readable records, create a normalized chart-friendly dataset, and provide a dashboard that remains useful when optional community plugins are unavailable.

## Trigger conditions

Use when the user asks to create a spending dashboard, add charts to receipt notes, restructure financial records for Bases/Dataview, compare months/currencies/categories, or make a finance dashboard work without assuming a plugin installation.

## Core workflow

1. Resolve and inspect the concrete vault path. Read existing transaction notes and check `.obsidian/community-plugins.json` before choosing a rendering approach.
2. Preserve original transaction notes unless replacement/deletion is explicitly requested. If monthly files do not exist, split them from the combined source and verify each row count.
3. Normalize transactions into a durable, chart-friendly dataset. Recommended columns: `date`, `time`, `month`, numeric `amount`, explicit `currency`, `direction`, `sender`, `recipient`, `merchant`, `category`, `comment`, source identifier such as `gmail_message`, and original `description`.
4. Parse locale-specific amounts carefully. For Indonesian rupiah, remove thousands periods and convert the decimal comma; for USD, convert the decimal comma to a period. Store numbers without currency symbols in the normalized dataset.
5. Never aggregate IDR and USD into one total without an explicitly supplied exchange rate. Show separate currency totals and label charts accordingly.
6. Use the least-dependent dashboard implementation:
   - If Dataview is explicitly requested, install/enable the Dataview community plugin only with the user's direction, then use a `dataviewjs` block querying the individual transaction-note properties. Add controls for month/currency/direction/category and render currency-separated summaries/charts.
   - If an installed chart plugin fits, create a plugin-backed chart or Base.
   - Otherwise create a dependency-free Markdown dashboard with tables and inline SVG charts, keeping the normalized CSV as the source of truth.
   - Do not silently edit Obsidian plugin configuration or install community plugins unless explicitly requested.
7. Link the dashboard to the normalized source, monthly notes, and categorization reference. Keep category definitions separate from transaction data.
8. Preserve corrections and comments from source records. Do not reclassify ambiguous transactions merely to make charts cleaner.
9. Verify programmatically: normalized row count equals source row count; monthly counts match; required columns and controlled values are valid; promised dashboard sections exist; displayed totals match independently calculated totals.
10. Report exact absolute paths and whether charts are static, plugin-backed, or both.

## Recommended dashboard sections

- At-a-glance monthly transaction counts
- Monthly outgoing and incoming by currency
- Spending by category, separately for each currency
- Review list for `Other` or ambiguous categories
- Links to monthly source notes and categorization rules
- A data-scope callout with row counts and currency handling

## Data integrity rules

- Treat `incoming` and `outgoing` as separate measures; do not subtract them unless requested.
- Keep source message IDs or equivalent provenance fields.
- Preserve the original description when extracting a shorter merchant label.
- Keep category and comment separate: category is classification, comment is explanation or subcategory.
- Preserve user-provided category corrections exactly in normalized output and dashboard source.
- Currency-specific category charts should sum to the corresponding currency/direction total; verify this invariant.

## Plugin and rendering pitfalls

- Obsidian Bases supports structured note properties, filtering, grouping, and summaries, but standard bar/line charts may require a community view/plugin.
- A CSV is a normalized source but is not automatically a row-per-file Bases dataset. Do not promise an interactive Bases chart from a CSV alone.
- Static SVG charts render without a plugin but do not update automatically when the CSV changes. Say this explicitly and regenerate them after source changes.
- Dataview, DataviewJS, and chart plugins may not be installed. Check availability instead of writing unsupported code blocks.
- Do not mix currencies in a chart label or summary.
- Avoid fragile Markdown parsing: split table rows by columns, validate field counts, and assert the final count.

## Supporting reference

See `references/receipt-dashboard-pattern.md` for a reusable normalized schema, validation invariants, and a dependency-free dashboard pattern.

## Completion checklist

- [ ] Original records preserved unless replacement was explicitly requested.
- [ ] Normalized dataset created with numeric amounts and explicit currencies.
- [ ] Dashboard links to source and categorization notes.
- [ ] Currency totals are separated.
- [ ] Charts are labeled static or plugin-backed.
- [ ] Row counts, schema, totals, and dashboard sections were verified.
- [ ] No credentials or unnecessary personal data were copied into the dashboard.
