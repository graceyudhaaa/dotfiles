# AniList public GraphQL adapter reference

## Supported API surface

- GraphQL endpoint: `https://graphql.anilist.co` (POST JSON with `query` and `variables`).
- Public media search, media metadata, and public user lists do not require a token.
- Read-only scope is a good default. Do not imply private-list access or account edits are supported by this unauthenticated adapter.
- Send `Content-Type: application/json`, `Accept: application/json`, and a browser-like `User-Agent` (`Mozilla/5.0`); AniList may return HTTP 403 without the latter.
- Respect the approximate API limit of 30 requests/minute. Keep requests bounded and avoid unnecessary per-item calls.

## Useful GraphQL shapes

Media search:

```graphql
query ($search: String!, $type: MediaType!, $perPage: Int!) {
  Page(perPage: $perPage) {
    media(search: $search, type: $type, sort: SEARCH_MATCH) {
      id
      title { romaji english native }
      type format episodes chapters volumes
      season seasonYear genres siteUrl
    }
  }
}
```

Public user lists can use `MediaListCollection(userName: $userName, type: $type)` and return `user { name siteUrl }`, list names, entry status/score/progress, completion date, and media title/ID/URL. Media details can be fetched with `Media(id: $id)`, selecting only fields the tool needs.

## Adapter and verification pattern

A proven minimal tool set is:

- `search_media(search, media_type, per_page)` — validate `ANIME`/`MANGA`, clamp page size, return compact matching media.
- `get_media_details(media_id)` — return metadata for one media ID and a clear not-found error.
- `get_user_lists(username, media_type)` — retrieve public lists only.

For a local Hermes stdio server, implement with the installed Python MCP SDK (`mcp.server.fastmcp`), use `urllib` or another available HTTP client with a finite timeout, and run it using the same interpreter that contains the MCP SDK. Verify in layers:

1. Call a harmless search directly through the adapter and inspect the live response.
2. Add the server with `hermes mcp add NAME --command /absolute/path/to/python --args /absolute/path/to/server.py` (`--args` must be last).
3. Review and explicitly confirm only the intended tools.
4. Check `hermes mcp list` and `hermes mcp test NAME` for enabled state, handshake, and tool discovery.
5. Start a fresh Hermes session; MCP discovery occurs at startup.

A verified implementation discovered all three tools and a live search for `Frieren` returned three ranked results. Treat that as a validation pattern, not a guarantee of current API data.

## Failure handling

- HTTP 403: confirm the required User-Agent header and check for provider-side restrictions; do not bypass access controls.
- HTTP 400 / GraphQL errors: surface the provider's bounded error message and verify query syntax/variables.
- Null English title or episode/chapter totals are normal; preserve nullable values and fall back to romaji for display.
- Duplicate media can occur across custom lists. Preserve list membership or deduplicate by `media.id` only when the caller asks for a title-level view.
- A successful MCP handshake proves server discovery, not upstream API health; perform a harmless live API request separately.
