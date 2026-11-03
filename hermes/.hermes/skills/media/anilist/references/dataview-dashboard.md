# DataviewJS Dashboard for the AniList Sync (references)

Companion to the `anilist` skill. Covers the local non-kanban tracking dashboard built in Aug 2026:
`Fun/Watchlist/Anime & Manga Dashboard.md` in the bruh-vault.

## What the dashboard does

Five dataviewjs blocks, all reading the synced notes live:

| Block | Source | Shows |
|---|---|---|
| Overview | parts of all notes | notes/parts tracked, Watching/Planning/Completed/Dropped counts split Anime vs Manga |
| Currently Watching / Reading | parts with status in {Watching, Reading, Rewatching} | note link, part, media, progress |
| Planning | parts with status Planning | note link, part, media |
| Completed | parts with status Completed | note link, part, media, progress, score |
| Highest Scores | parts with numeric score > 0 | sorted desc, top 20 |

Key design: counts are **part-based** (like AniList stats), not note-based, and franchise
parts are parsed **live from the `## Parts` markdown table** — never from the static
`Completed Parts:` / `Planning Parts:` frontmatter counts. That makes the dashboard update
when the user edits a part row inside a franchise note.

## The async pattern (the critical part)

`dv.io.load(path)` returns a **Promise**. Calling string methods on it throws:

```
Evaluation Error: TypeError: src.match is not a function
    at parseParts (eval at <anonymous> (plugin:dataview), <anonymous>:5:17)
```

Correct shape (used in all 5 blocks):

```js
async function parseParts(page) {
  const src = await dv.io.load(page.file.path) || "";
  const m = src.match(/## Parts\s*\n(.*)/s);
  if (!m) return [];
  const rows = [];
  for (const line of m[1].split("\n")) {
    if (!line.trim().startsWith("|")) continue;
    const cells = line.split("|").map(c => c.trim());
    if (cells.length < 6) continue;
    const [part, status, progress] = cells.slice(1, 4);
    if (part === "Part" || part === "---") continue;   // NOT part.includes("-")!
    rows.push({ part, status, progress });
  }
  return rows;
}

async function partsOf(page) {
  if (page.tracking === "Franchise") return parseParts(page);
  return [{ part: page.file.name, status: page.status, progress: page.progress || "" }];
}
```

Callers must await, e.g. the table-building row in the section blocks:

```js
const rows = (await Promise.all(all.map(async p => (await partsOf(p)).map(r => ({...r, note: p.file.link, media: p.media})))))
  .flat()
  .filter(r => ["Watching", "Reading", "Rewatching"].includes(r.status))
  .sort(a => a.note.path);
dv.table(["Note", "Part", "Media", "Progress"],
  rows.map(r => [r.note, r.part, r.media, r.progress || "—"]));
```

And the Overview part-aggregator:

```js
const partRows = async items => {
  const rows = [];
  for (const p of items) {
    for (const r of await partsOf(p)) rows.push({...r, media: p.media});
  }
  return rows;
};
const [aParts, mParts, tParts] = await Promise.all([partRows(anime), partRows(manga), partRows(all)]);
const stat = (rows, status) => rows.filter(r => r.status === status).length;
```

Notes:
- DataviewJS evaluates blocks in an async context (`asyncEvalInContext`), so top-level
  `await` is valid — no IIFE wrapper needed.
- `dv.pages('"Folder"')` + `.where(p => p.media === "Anime")` filters by the frontmatter
  the generator writes. Without `Media:` frontmatter, legacy notes (e.g. the JoJo OVA stub)
  leak into queries.
- An `async` `parseParts` used from a *synchronous* context silently returns a Promise
  (`.length` is `undefined`, `.map` missing) — it degrades, doesn't crash. Always await.

## Frontmatter the generator must write for Dataview

Standalone: `Media: Anime|Manga`, `Tracking: Title`, `Status`, `Progress`, `Score`, `Season`, `AniList`.
Franchise: `Media`, `Tracking: Franchise`, `Status: <single status | Mixed>`, plus
`Parts:`, `Completed Parts:`, `Current Parts:`, `Planning Parts:`, `Dropped Parts:` counts
derived from the parts table. `Status` for franchises with mixed parts should be `Mixed`
(avoids lying in the note-level view; the dashboard ignores it and uses part rows).

## Verifying dataviewjs syntax without Obsidian

node/bun/deno are often absent. Recipe that worked:

```bash
pip install esprima        # pure-Python JS parser
```

```python
import re, pathlib, esprima
t = pathlib.Path("Anime & Manga Dashboard.md").read_text()
for i, b in enumerate(re.findall(r"```dataviewjs\n(.*?)\n```", t, re.S), 1):
    esprima.parseScript(f"async function __c() {{\n{b}\n}}", {"ecmaVersion": 2022})
    print(f"block {i}: OK")
```

Why the wrapper: `parseScript` and `parseModule` both reject **top-level await**, which is
exactly what DataviewJS supports. Wrapping in an async function makes awaits legal and gives
a true syntax check. A bare `parseScript(block)` will report "Unexpected identifier" at the
first `await` line — that is the parser's limitation, NOT a code error.

## Data-shape sanity check (mirror the parser in Python)

Before trusting the dashboard, replicate `parseParts` in Python over every franchise note and
assert: every part row has a known status, every franchise note yields ≥1 part, and total
parts == total distinct media ids from AniList. This caught the `Yu-Gi-Oh!` separator bug
before the user did.
