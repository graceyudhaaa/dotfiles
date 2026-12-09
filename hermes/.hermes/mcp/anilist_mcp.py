"""Read-only AniList MCP adapter using the public GraphQL API."""

from __future__ import annotations

import json
from typing import Any
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

from mcp.server.fastmcp import FastMCP


API_URL = "https://graphql.anilist.co"
USER_AGENT = "Mozilla/5.0 (compatible; AniListMCP/1.0)"
mcp = FastMCP("anilist")


def graphql(query: str, variables: dict[str, Any]) -> dict[str, Any]:
    body = json.dumps({"query": query, "variables": variables}).encode("utf-8")
    request = Request(
        API_URL,
        data=body,
        headers={
            "Content-Type": "application/json",
            "Accept": "application/json",
            "User-Agent": USER_AGENT,
        },
        method="POST",
    )
    try:
        with urlopen(request, timeout=25) as response:
            payload = json.loads(response.read().decode("utf-8"))
    except HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")[:1200]
        raise ValueError(f"AniList API returned HTTP {exc.code}: {detail}") from exc
    except (URLError, TimeoutError) as exc:
        raise ValueError(f"Could not reach AniList API: {exc}") from exc
    except json.JSONDecodeError as exc:
        raise ValueError("AniList returned invalid JSON") from exc

    if payload.get("errors"):
        messages = "; ".join(str(item.get("message", item)) for item in payload["errors"])
        raise ValueError(f"AniList GraphQL error: {messages}")
    return payload.get("data", {})


def validate_media_type(media_type: str) -> str:
    normalized = media_type.upper()
    if normalized not in {"ANIME", "MANGA"}:
        raise ValueError("media_type must be ANIME or MANGA")
    return normalized


@mcp.tool()
def search_media(search: str, media_type: str = "ANIME", per_page: int = 10) -> dict[str, Any]:
    """Search AniList for anime or manga titles; public, read-only, no login required."""
    if not search.strip():
        raise ValueError("search must not be empty")
    media_type = validate_media_type(media_type)
    per_page = max(1, min(int(per_page), 25))
    query = """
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
    """
    return graphql(query, {"search": search.strip(), "type": media_type, "perPage": per_page})["Page"]["media"]


@mcp.tool()
def get_media_details(media_id: int) -> dict[str, Any]:
    """Get AniList metadata for a media ID (anime or manga); public and read-only."""
    query = """
    query ($id: Int!) {
      Media(id: $id) {
        id
        title { romaji english native }
        type format status description(asHtml: false)
        episodes chapters volumes
        season seasonYear startDate { year month day } endDate { year month day }
        genres averageScore meanScore popularity favourites siteUrl
        studios(isMain: true) { nodes { name siteUrl } }
      }
    }
    """
    data = graphql(query, {"id": int(media_id)}).get("Media")
    if data is None:
        raise ValueError(f"AniList media ID {media_id} was not found")
    return data


@mcp.tool()
def get_user_lists(username: str, media_type: str = "ANIME") -> dict[str, Any]:
    """Read a user's public AniList anime or manga lists; no login or write access."""
    if not username.strip():
        raise ValueError("username must not be empty")
    media_type = validate_media_type(media_type)
    query = """
    query ($userName: String!, $type: MediaType!) {
      MediaListCollection(userName: $userName, type: $type) {
        user { name siteUrl }
        lists {
          name isCustomList isSplitCompletedList
          entries {
            status score progress repeat
            completedAt { year month day }
            media {
              id
              title { romaji english native }
              type format episodes chapters volumes
              season seasonYear genres siteUrl
            }
          }
        }
      }
    }
    """
    data = graphql(query, {"userName": username.strip(), "type": media_type}).get("MediaListCollection")
    if data is None:
        raise ValueError(f"AniList user '{username}' was not found or has no public lists")
    return data


if __name__ == "__main__":
    mcp.run(transport="stdio")
