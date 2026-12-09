---
name: anilist
description: "AniList to Obsidian notes sync: per-title, franchise parts."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [AniList, Anime, Manga, Obsidian, Sync, GraphQL, Watchlist]
    category: media
    related_skills: [obsidian]
---

# AniList → Obsidian Sync

Pull a user's public AniList anime/manga lists over GraphQL (no auth token needed) and generate one Obsidian note per distinct title. Multi-part franchises (JoJo parts, Gintama seasons, Evangelion rebuilds, Berserk 1997/2016, FLCL, Ghost in the Shell, Lupin, KonoSuba…) collapse into ONE note whose `## Parts` table references each part with status / progress / score / AniList URL.

Proven Aug 2026 on a 334-anime / 33-manga profile (266 + 33 distinct titles → 222 notes). Works for any public profile.

## When to use

- "Sync my vault's anime/manga sections with my AniList profile"
- Refresh previously synced notes after progress/score changes on AniList
- Build per-title notes from any public AniList user

## Workflow

1. **Fetch** — `scripts/fetch_anilist.py` writes `/tmp/anilist_sync.json`:
   ```bash
   python3 ~/.hermes/skills/media/anilist/scripts/fetch_anilist.py
   ```
   Query is `MediaListCollection(userName: $user, type: $type)`; full query + field quirks in `references/anilist-graphql-api.md`.

2. **Generate notes** — `scripts/generate_notes.py` writes into the vault:
   ```bash
   python3 ~/.hermes/skills/media/anilist/scripts/generate_notes.py
   ```
   Defaults: user `handful4746`, vault `/home/graceyudha/bruh-vault`, anime → `Fun/Watchlist/Anime/Series/`, manga → `Fun/Watchlist/Manga/Series/` (dirs auto-created). Override with `ANILIST_USER`, `ANILIST_JSON`, `VAULT_PATH`.

3. **Verify** — the generator prints `media ids not covered: []` and a note count. Independently: every note must contain `anilist.co/` (only exception: an intentional stub), and `distinct ids − ids folded into franchises + franchise notes` must equal the file count.

## Note format (user's vault convention — preserve it)

Standalone:
```
---
Title: <english title, romaji fallback>
MyAnimeList: <only when preserved from an existing vault note>
Type: TV | MOVIE | OVA | ONA | TV_SHORT | SPECIAL | Manga
Status: Watching | Completed | Planning | Dropped | Rewatching
Progress: 12/26 ep | 4/174 ch
Score: 8.5
Season: Fall 2022
AniList: https://anilist.co/anime/<id>
---
Genres: #comedy #sliceoflife     (hashtags, alnum-only)
```
Franchise notes: `Type: Anime`/`Type: Manga`, profile URL as AniList, body has `## Parts` table `| Part | Status | Progress | Score | Completed | AniList |`.

## Local tracking dashboard (non-kanban)

`Fun/Watchlist/Anime & Manga Dashboard.md` is the local AniList-style view: a DataviewJS page with Overview / Currently Watching / Planning / Completed / Highest Scores tables. It answers "how do I track progress in the vault without a kanban board?" Design rules:

- Every generated note carries `Media:` (`Anime`/`Manga`) and `Tracking:` (`Title`/`Franchise`) frontmatter so Dataview can filter by section and by franchise-vs-single-title.
- Franchise notes carry `Parts:` / `Completed Parts:` / `Current Parts:` / `Planning Parts:` / `Dropped Parts:` counts derived from the `## Parts` table.
- The dashboard parses the `## Parts` tables LIVE rather than trusting the static counts, so editing a part row in a franchise note updates the dashboard with zero extra bookkeeping. Overview stats count parts (like AniList's stats), not notes.
- The user keeps manual kanban/legacy trackers (Schedule.md, HiAnime!/Netflix trackers) — the dashboard coexists with them; never merge or delete them.

Full block patterns, the async code shape, and the debugging transcript: `references/dataview-dashboard.md`.

## Pitfalls

- **HTTP 403** from `graphql.anilist.co`: API rejects requests without a browser-like `User-Agent` (e.g. `Mozilla/5.0`). Always send one.
- **HTTP 400**: GraphQL syntax error — one stray `}` kills the whole request. Write the query in a real `.py` file; inline `python3 -c` one-liners with embedded GraphQL both trip the security scanner and are harder to debug.
- **One list entry per custom list, not per title**: `MediaListCollection.lists[]` mirrors the user's custom lists (here: Watching, Miruro, Planning, Rewatching, Dropped, Completed). The same title can appear in several lists — dedupe by `media.id`. If a title is in 2+ lists, render a per-list table (`| List | Status | Progress | Score | Completed |`) under the frontmatter.
- **Filename collisions with existing vault notes**: AniList titles differ in case/punctuation from existing files (`BOCCHI THE ROCK!` vs `Bocchi the Rock!`, `Beck: Mongolian Chop Squad` vs `Beck Mongolian Chop Squad`). Keep a `FILENAME_OVERRIDES` map keyed by media id → existing filename, or you get duplicate files (Linux is case-sensitive).
- **Sanitize filenames**: strip `\ / : * ? " < > |` and trailing dots before writing.
- **Fold, don't delete**: when a part had its own note (JoJo OVA), overwrite it with a stub pointing at the merged franchise note via `[[wikilink]]`.
- **Nulls**: ongoing series have `episodes: null`; uncompleted entries have all-null `completedAt`; unset score is `0` — render `-`, never a dangling `" ep"` cell.
- **Cross-link anime↔manga** when the same franchise exists in both sections (same filename in both dirs): append `## Related` with `[[Name]] (Manga)` / `[[Name]] (Anime)`.
- **Leave other trackers alone**: kanban Schedule.md, HiAnime!/Netflix trackers, legacy Watchlist.md are separate manual systems — do not rewrite or delete them unless asked.
- **Dashboard metadata is part of the sync contract**: every generated note must retain `Media:` and `Tracking:` frontmatter; franchise notes also need part-count fields. Verify these after generator changes or the Dataview dashboard will go blank or miscount.
- **`dv.io.load()` is ASYNC in DataviewJS**: it returns a Promise; calling `.match()` on it throws `TypeError: src.match is not a function`. Always `await dv.io.load(page.file.path)` inside an `async function parseParts(page)`, and thread the await through every caller (`partsOf`, row builders, `Promise.all`). Top-level `await` IS valid inside dataviewjs blocks (Dataview evaluates them in an async context) — a script-mode JS parser will reject it; that's a parser limitation, not a code error.
- **Separator-row detection in parsed markdown tables**: skip rows with `part === "---"`, NOT `part.includes("-")` — hyphenated titles like `Yu-Gi-Oh!` or `Steel Ball Run 2nd-3rd STAGE` get silently dropped by the `includes` check.
- **Syntax-check dataviewjs blocks without Obsidian**: node may not be installed; `pip install esprima` gives a pure-Python parser. Wrap each ```dataviewjs block in `async function __c() { … }` and run `esprima.parseScript(wrapped, {"ecmaVersion": 2022})` — plain `parseScript`/`parseModule` reject top-level await, which is exactly the feature DataviewJS supports, so the wrapper is required for a true check.

## Support files

- `scripts/fetch_anilist.py` — fetch both lists, save JSON.
- `scripts/generate_notes.py` — vault generator: franchise map, filename overrides, cross-linking, stubs.
- `references/anilist-graphql-api.md` — query, response shape, API quirks.
- `references/dataview-dashboard.md` — DataviewJS dashboard blocks, async patterns, esprima syntax-check recipe, error transcript.
