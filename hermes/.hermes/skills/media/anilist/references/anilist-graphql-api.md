# AniList GraphQL API notes

Endpoint: `https://graphql.anilist.co` — POST, JSON body `{"query": ..., "variables": ...}`.
No auth required for public profile lists. Rate limit ~30 req/min; the two-query fetch (ANIME + MANGA) is comfortably inside it.

## Headers (all required in practice)

- `Content-Type: application/json`
- `Accept: application/json`
- `User-Agent: Mozilla/5.0` — **without a browser-like UA the API returns HTTP 403 Forbidden.**

## Query (verified working 2026-08)

```graphql
query($user:String!, $type:MediaType!){
  MediaListCollection(userName:$user, type:$type){
    lists{
      name
      entries{
        status score progress repeat
        completedAt{year month day}
        media{
          id
          title{romaji english native}
          type format episodes chapters volumes
          season seasonYear genres siteUrl
        }
      }
    }
  }
}
```

## Response shape

- `data.MediaListCollection.lists[]` — one object PER CUSTOM LIST; `name` is the list label (observed: Watching, Miruro, Planning, Rewatching, Dropped, Completed, Reading). **The same media.id can appear in several lists** — dedupe by `media.id`; show a per-list table when a title lives in 2+ lists.
- `entries[]`:
  - `status`: CURRENT / COMPLETED / PLANNING / DROPPED / PAUSED / REPEATING
  - `score`: 0 = unset (100-point scale not used here; 10-scale decimals like 8.5 appear)
  - `progress`: episodes (ANIME) or chapters (MANGA) consumed; 0 when unstarted
  - `repeat`: rewatch count
  - `completedAt`: `{year, month, day}`, all null until completed
- `media`:
  - `title.english` may be **null** → fall back to `title.romaji`
  - `format` values observed: TV, TV_SHORT, MOVIE, OVA, ONA, SPECIAL, MUSIC (e.g. On Your Mark), MANGA, ONE_SHOT
  - `episodes` is **null for ongoing/airing** series even when the user has progress (e.g. Detective Conan 56/∞, LIAR GAME)
  - `chapters`/`volumes` null for ongoing manga
  - `season`/`seasonYear` **null for manga** entries
  - `genres`: array of strings; `siteUrl`: canonical AniList page

## Quirks / failure modes seen

- `MediaListGroup.isCompletedList` is not a valid AniList GraphQL field. If querying list-group flags, use `isSplitCompletedList` (with `isCustomList`) instead; the former caused HTTP 400s on public profile reads.
- HTTP 400 with `{"errors":[{"message":"Syntax Error: Unexpected }"}]}` — GraphQL is brace-sensitive; an extra `}` anywhere invalidates the whole request. Keep the query in a file, not an inline `python3 -c` string (also avoids the security scanner flagging embedded GraphQL payloads).
- A franchise is often split across many media ids (JoJo: 12 anime entries incl. both OVAs + Steel Ball Run stages; Gintama: 12 season/movie entries; Evangelion: TV + Death&Rebirth + EoE + 4 Rebuild movies). One-note-per-title generation MUST merge these; a naive one-note-per-entry run produces ~300 notes with 60+ duplicates of the same franchise.
- `siteUrl` distinguishes type: `https://anilist.co/anime/<id>` vs `https://anilist.co/manga/<id>` — useful for cross-linking and verification.
