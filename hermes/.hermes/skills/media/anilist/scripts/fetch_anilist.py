#!/usr/bin/env python3
"""Fetch AniList ANIME + MANGA lists for a user and save to a JSON file.

Usage:
    python3 fetch_anilist.py [username]
Env overrides: ANILIST_USER (default handful4746), ANILIST_JSON (default /tmp/anilist_sync.json)

Output shape:
    {"ANIME": [{"list": <custom list name>, "status": ..., "score": ...,
                "progress": ..., "repeat": ..., "completedAt": {...},
                "media": {...}}], "MANGE": [...]}

Notes:
- Requires a browser-like User-Agent or the API returns HTTP 403.
- Same media.id can appear in MULTIPLE lists (user's custom lists) — dedupe downstream.
"""
import json, os, sys, urllib.request, urllib.error

QUERY = """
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
"""

def fetch(user: str, typ: str) -> list:
    payload = json.dumps({"query": QUERY, "variables": {"user": user, "type": typ}}).encode()
    req = urllib.request.Request(
        "https://graphql.anilist.co", data=payload,
        headers={"Content-Type": "application/json", "Accept": "application/json",
                 "User-Agent": "Mozilla/5.0"},
    )
    with urllib.request.urlopen(req, timeout=60) as resp:
        out = json.load(resp)
    if "errors" in out:
        raise RuntimeError(f"AniList error: {out['errors']}")
    rows = []
    for lst in out["data"]["MediaListCollection"]["lists"]:
        for e in lst["entries"]:
            rows.append({
                "list": lst["name"],
                "status": e["status"], "score": e["score"],
                "progress": e["progress"], "repeat": e["repeat"],
                "completedAt": e["completedAt"],
                "media": e["media"],
            })
    return rows

if __name__ == "__main__":
    user = os.environ.get("ANILIST_USER") or (sys.argv[1] if len(sys.argv) > 1 else "handful4746")
    out_path = os.environ.get("ANILIST_JSON", "/tmp/anilist_sync.json")
    data = {typ: fetch(user, typ) for typ in ("ANIME", "MANGA")}
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    print({k: len(v) for k, v in data.items()}, "->", out_path)
