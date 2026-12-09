#!/usr/bin/env python3
"""Generate per-title Obsidian notes from AniList sync JSON.

Usage:
    python3 generate_notes.py
Env overrides:
    ANILIST_JSON  (default /tmp/anilist_sync.json — output of fetch_anilist.py)
    VAULT_PATH    (default /home/graceyudha/bruh-vault)

Layout (mirrors the user's vault convention):
    <vault>/Fun/Watchlist/Anime/Series/<Title>.md
    <vault>/Fun/Watchlist/Manga/Series/<Title>.md   (created if missing)

Behavior:
- One note per distinct media.id. Titles tracked in multiple custom lists get a
  per-list table under the frontmatter.
- Franchise/seasonal entries (FRANCHISES map) collapse into ONE note with a
  `## Parts` table referencing each part's status/progress/score/AniList URL.
- FILENAME_OVERRIDES keeps existing vault filenames (case/punctuation differs
  from AniList titles, e.g. "Bocchi the Rock!" vs "BOCCHI THE ROCK!").
- Franchises present in both sections get `## Related` wikilinks.
- A part that previously had its own note is stubbed, not deleted.
Prints coverage: notes written + any media ids not covered.
"""
import json, os, pathlib, re, unicodedata

DATA = json.load(open(os.environ.get("ANILIST_JSON", "/tmp/anilist_sync.json")))
VAULT = pathlib.Path(os.environ.get("VAULT_PATH", "/home/graceyudha/bruh-vault"))
ANIME_DIR = VAULT / "Fun/Watchlist/Anime/Series"
MANGA_DIR = VAULT / "Fun/Watchlist/Manga/Series"

def by_media(typ):
    d = {}
    for r in DATA[typ]:
        d.setdefault(r["media"]["id"], []).append(r)
    return d

def title_of(m):
    return m["title"]["english"] or m["title"]["romaji"]

def fmt_tags(genres):
    return " ".join("#" + re.sub(r"[^a-z0-9]", "", g.lower()) for g in genres)

def status_word(s):
    return {"CURRENT": "Watching", "COMPLETED": "Completed", "PLANNING": "Planning",
            "DROPPED": "Dropped", "PAUSED": "Paused", "REPEATING": "Rewatching"}.get(s, s.title())

def total_of(m):
    return m["episodes"] or m.get("chapters")

def season_str(m):
    if m.get("season") and m.get("seasonYear"):
        return f"{m['season'].title()} {m['seasonYear']}"
    return str(m["seasonYear"]) if m.get("seasonYear") else ""

def unit(m):
    return "ep" if m["type"] == "ANIME" else "ch"

def progress_str(e, m):
    if e["progress"] and total_of(m):
        return f"{e['progress']}/{total_of(m)}"
    return str(e["progress"]) if e["progress"] else ""

def completed_str(e):
    c = e["completedAt"]
    return f"{c['year']:04d}-{c['month']:02d}-{c['day']:02d}" if c and c.get("year") else ""

def score_str(e):
    return str(e["score"]) if e["score"] else ""

def frontmatter(title, typ, url, mal=None, status=None, progress=None, score=None,
                season=None, format_=None, media=None, tracking=None, part_counts=None):
    lines = ["---", f"Title: {title}"]
    if media:
        lines.append(f"Media: {media}")
    if tracking:
        lines.append(f"Tracking: {tracking}")
    if mal:
        lines.append(f"MyAnimeList: {mal}")
    lines.append(f"Type: {format_ or typ}")
    if status:
        lines.append(f"Status: {status}")
    if progress:
        lines.append(f"Progress: {progress}")
    if score:
        lines.append(f"Score: {score}")
    if season:
        lines.append(f"Season: {season}")
    if part_counts is not None:
        for key in ("Parts", "Completed Parts", "Current Parts", "Planning Parts", "Dropped Parts"):
            lines.append(f"{key}: {part_counts[key]}")
    lines.append(f"AniList: {url}")
    lines.append("---")
    return "\n".join(lines) + "\n"

# ---- franchise definitions: section -> filename -> {title, mal?, entries: {media_id: part_label}} ----
# Edit the map when the profile's franchises change. Entries whose media id is absent
# from the fetched data are skipped safely.
FRANCHISES = {
    "ANIME": {
        "JoJo's Bizarre Adventure.md": {
            "title": "JoJo's Bizarre Adventure",
            "mal": "https://myanimelist.net/anime/14719",
            "entries": {
                14719: "Parts 1-2: Phantom Blood & Battle Tendency (TV)",
                20474: "Part 3: Stardust Crusaders",
                20799: "Part 3: Stardust Crusaders - Battle in Egypt",
                21450: "Part 4: Diamond is Unbreakable",
                102883: "Part 5: Golden Wind",
                131942: "Part 6: Stone Ocean (1st cour)",
                146722: "Part 6: Stone Ocean (2nd cour)",
                21778: "Spin-off: Thus Spoke Rohan Kishibe",
                665: "OVA (2000)",
                666: "OVA (1993)",
                190327: "Part 7: Steel Ball Run 1st STAGE",
                210482: "Part 7: Steel Ball Run 2nd-3rd STAGE",
            },
        },
        "Neon Genesis Evangelion.md": {
            "title": "Neon Genesis Evangelion",
            "mal": "https://myanimelist.net/anime/30/",
            "entries": {
                30: "TV (1995)",
                31: "Movie: Death & Rebirth",
                32: "Movie: The End of Evangelion",
                2759: "Rebuild: 1.0 You Are (Not) Alone",
                3784: "Rebuild: 2.0 You Can (Not) Advance",
                3785: "Rebuild: 3.0 You Can (Not) Redo",
                3786: "Rebuild: 3.0+1.0 Thrice Upon a Time",
            },
        },
        "Berserk.md": {
            "title": "Berserk",
            "mal": "https://myanimelist.net/anime/33",
            "entries": {
                33: "Berserk (1997)",
                21560: "Berserk (2016)",
                10218: "Movie: The Golden Age Arc I - The Egg of the King",
            },
        },
        "Gintama.md": {
            "title": "Gintama",
            "mal": "https://myanimelist.net/anime/918",
            "entries": {
                918: "Season 1 (2006)",
                9969: "Season 2 (2011)",
                15417: "Season 2 Part 2 (2012)",
                20996: "Season 3 (2013)",
                97889: "Season 4 (2015)",
                99714: "Slip Arc (2017)",
                100784: "Silver Soul Arc (2018)",
                101925: "Silver Soul Arc - Second Half War (2018)",
                114129: "Movie: THE VERY FINAL",
                126819: "Special: THE SEMI-FINAL",
                2951: "Special: Jump Festa 2005",
                197474: "Movie 2026: Yoshiwara in Flames",
            },
        },
        "FLCL.md": {
            "title": "FLCL",
            "entries": {227: "FLCL", 21746: "Progressive", 21748: "Alternative",
                        146472: "Grunge", 146473: "Shoegaze"},
        },
        "Ghost in the Shell.md": {
            "title": "Ghost in the Shell",
            "entries": {
                43: "Movie (1995)",
                467: "Stand Alone Complex",
                801: "Stand Alone Complex 2nd GIG",
                1566: "SAC - Solid State Society",
                106154: "SAC_2045",
                117756: "SAC_2045 Season 2",
                177699: "TV (2026)",
            },
        },
        "Lupin the 3rd.md": {
            "title": "Lupin the 3rd",
            "entries": {1412: "Part I", 1425: "Part 2", 1426: "Part 3",
                        20906: "Part IV", 100957: "Part V", 155925: "ZERO"},
        },
        "KonoSuba.md": {
            "title": "KonoSuba",
            "entries": {21202: "Season 1", 21699: "Season 2",
                        150075: "Spin-off: An Explosion on This Wonderful World!"},
        },
        "Hunter x Hunter.md": {
            "title": "Hunter x Hunter",
            "entries": {136: "Hunter x Hunter (1999)", 11061: "Hunter x Hunter (2011)"},
        },
        "Rurouni Kenshin.md": {
            "title": "Rurouni Kenshin",
            "entries": {45: "Rurouni Kenshin (1996)", 142877: "Rurouni Kenshin (2023)"},
        },
        "Captain Tsubasa.md": {
            "title": "Captain Tsubasa",
            "entries": {2116: "Captain Tsubasa (1983)", 100745: "Captain Tsubasa (2018)"},
        },
        "Fist of the North Star.md": {
            "title": "Fist of the North Star",
            "entries": {967: "Fist of the North Star (1984)", 169228: "Hokuto no Ken (2026)"},
        },
        "Star Blazers.md": {
            "title": "Star Blazers",
            "entries": {3067: "Movie: Farewell to Space Battleship Yamato",
                        1651: "The Comet Empire", 12029: "Space Battleship Yamato 2199",
                        144779: "Space Battleship Yamato 3199"},
        },
        "Himouto! Umaru-chan.md": {
            "title": "Himouto! Umaru-chan",
            "entries": {20987: "Season 1", 21328: "Umaru-chanS"},
        },
        "Tokyo Ghoul.md": {
            "title": "Tokyo Ghoul",
            "entries": {20605: "Season 1", 20850: "Tokyo Ghoul Root A"},
        },
        "Daily Lives of High School Boys.md": {
            "title": "Daily Lives of High School Boys",
            "entries": {11843: "TV", 12893: "Specials"},
        },
        "Haven't You Heard? I'm Sakamoto.md": {
            "title": "Haven't You Heard? I'm Sakamoto",
            "entries": {21595: "TV", 21862: "Special"},
        },
        "Yu-Gi-Oh!.md": {
            "title": "Yu-Gi-Oh!",
            "entries": {550: "Yu-Gi-Oh! (1998)", 481: "Yu-Gi-Oh! Duel Monsters"},
        },
        "BLAME!.md": {
            "title": "BLAME!",
            "entries": {1055: "BLAME! Ver.0.11", 3430: "Prologue", 3429: "Special",
                        21498: "Movie (2017)"},
        },
        "Ronin Warriors.md": {
            "title": "Ronin Warriors",
            "entries": {1264: "Ronin Warriors (1988)", 194318: "Yoroi-Shinden Samurai Troopers (2026)"},
        },
        "Sgt. Frog.md": {
            "title": "Sgt. Frog",
            "entries": {516: "TV", 176636: "Movie: Shin Keroro Gunsou"},
        },
        "Detective Conan.md": {
            "title": "Detective Conan",
            "mal": "https://myanimelist.net/anime/235/",
            "entries": {235: "TV", 212994: "Special: The Gold-Star Answer"},
        },
        "The Ramparts of Ice.md": {
            "title": "The Ramparts of Ice",
            "entries": {186497: "Season 1", 213805: "Season 2"},
        },
        "Naruto.md": {
            "title": "Naruto",
            "mal": "https://myanimelist.net/anime/20/Naruto",
            "entries": {20: "Naruto", 1735: "Naruto: Shippuden"},
        },
        "Jujutsu Kaisen.md": {
            "title": "Jujutsu Kaisen",
            "entries": {113415: "TV (2020)", 131573: "Movie: Jujutsu Kaisen 0"},
        },
    },
    "MANGA": {
        "JoJo's Bizarre Adventure.md": {
            "title": "JoJo's Bizarre Adventure",
            "entries": {
                31517: "Part 1: Phantom Blood",
                31630: "Part 2: Battle Tendency",
                30872: "Part 3: Stardust Crusaders",
                33006: "Part 4: Diamond is Unbreakable",
                33008: "Part 5: Golden Wind",
                33009: "Part 6: Stone Ocean",
                31706: "Part 7: Steel Ball Run",
                55515: "Part 8: JoJolion",
                138072: "Part 9: The JOJOLands",
                138070: "Spin-off: Shining Diamond's Demonic Heartbreak",
            },
        },
        # single-entry manga franchises exist so the manga note shares a name
        # with its anime counterpart and gets cross-linked
        "Chainsaw Man.md": {"title": "Chainsaw Man", "entries": {105778: "Chainsaw Man"}},
        "Monster.md": {"title": "Monster", "entries": {30001: "Monster"}},
        "Pluto.md": {"title": "Pluto", "entries": {30745: "Pluto"}},
        "Vinland Saga.md": {"title": "Vinland Saga", "entries": {30642: "Vinland Saga"}},
        "Look Back.md": {"title": "Look Back", "entries": {136807: "Look Back"}},
        "Kagurabachi.md": {"title": "Kagurabachi", "entries": {169355: "Kagurabachi"}},
        "Gachiakuta.md": {"title": "Gachiakuta", "entries": {144946: "Gachiakuta"}},
        "Smoking Behind the Supermarket with You.md": {
            "title": "Smoking Behind the Supermarket with You", "entries": {147149: "Manga"}},
        "I Made Friends with the Second Prettiest Girl in My Class.md": {
            "title": "I Made Friends with the Second Prettiest Girl in My Class",
            "entries": {148082: "Manga"}},
        "SKET Dance.md": {"title": "SKET Dance", "entries": {31414: "SKET Dance"}},
        "Berserk.md": {"title": "Berserk", "entries": {30002: "Berserk"}},
        "Jujutsu Kaisen.md": {
            "title": "Jujutsu Kaisen",
            "entries": {101517: "Jujutsu Kaisen", 105469: "Jujutsu Kaisen 0"},
        },
    },
}

# MAL links preserved from the vault's old series notes / watchlist
MAL_LINKS = {
    "ANIME": {20: "https://myanimelist.net/anime/20/Naruto", 918: "https://myanimelist.net/anime/918",
              57: "https://myanimelist.net/anime/57", 1: "https://myanimelist.net/anime/1",
              130003: "https://myanimelist.net/anime/47917/", 339: "https://myanimelist.net/anime/339",
              21804: "https://myanimelist.net/anime/33255", 235: "https://myanimelist.net/anime/235/",
              30: "https://myanimelist.net/anime/30/", 33: "https://myanimelist.net/anime/33",
              14719: "https://myanimelist.net/anime/14719"},
    "MANGA": {},
}

# existing notes in the vault keep their current filenames; new ones use AniList english title
FILENAME_OVERRIDES = {
    "ANIME": {130003: "Bocchi the Rock!.md", 57: "Beck Mongolian Chop Squad.md",
              21804: "The Disastrous Life of Saiki K..md"},
    "MANGA": {},
}

def sanitize(name):
    name = unicodedata.normalize("NFC", name)
    return re.sub(r'[\\/:*?"<>|]', "", name).strip().strip(".")

def gen_standalone(media_id, entries, typ):
    m = entries[0]["media"]
    t = title_of(m)
    mal = MAL_LINKS.get(typ, {}).get(media_id)
    e = entries[0]
    prog = progress_str(e, m)
    fmt = "Manga" if typ == "MANGA" else m["format"]
    fm = frontmatter(t, typ, m["siteUrl"], mal=mal, status=status_word(e["status"]),
                     progress=f"{prog} {unit(m)}" if prog else None,
                     score=score_str(e), season=season_str(m), format_=fmt,
                     media="Anime" if typ == "ANIME" else "Manga", tracking="Title")
    body = [fm, "", f"Genres: {fmt_tags(m['genres'])}", ""]
    if len(entries) > 1:
        body.append("| List | Status | Progress | Score | Completed |")
        body.append("| --- | --- | --- | --- | --- |")
        for x in entries:
            p = progress_str(x, m)
            body.append(f"| {x['list']} | {status_word(x['status'])} | {p} {unit(m)} | {score_str(x)} | {completed_str(x)} |")
        body.append("")
    return "\n".join(body)

def gen_franchise(fname, spec, typ):
    ids = [i for i in spec["entries"] if any(r["media"]["id"] == i for r in DATA[typ])]
    recs = {}
    for i in ids:
        recs[i] = next(r for r in DATA[typ] if r["media"]["id"] == i)
    mal = spec.get("mal") or (MAL_LINKS.get(typ, {}).get(ids[0]) if ids else None)
    part_statuses = [status_word(recs[i]["status"]) for i in ids]
    overall_status = part_statuses[0] if part_statuses and len(set(part_statuses)) == 1 else "Mixed"
    part_counts = {
        "Parts": len(part_statuses),
        "Completed Parts": part_statuses.count("Completed"),
        "Current Parts": sum(s in {"Watching", "Rewatching"} for s in part_statuses),
        "Planning Parts": part_statuses.count("Planning"),
        "Dropped Parts": part_statuses.count("Dropped"),
    }
    media_label = "Anime" if typ == "ANIME" else "Manga"
    fm = frontmatter(spec["title"], media_label,
                     "https://anilist.co/user/handful4746", mal=mal, status=overall_status,
                     media=media_label, tracking="Franchise", part_counts=part_counts)
    genres = fmt_tags(recs[ids[0]]["media"]["genres"]) if ids else ""
    body = [fm, "", f"Genres: {genres}", "", "## Parts", "",
            "| Part | Status | Progress | Score | Completed | AniList |",
            "| --- | --- | --- | --- | --- | --- |"]
    for i in ids:
        rec = recs[i]
        m2 = rec["media"]
        p = progress_str(rec, m2)
        prog = f"{p} {unit(m2)}" if p else "-"
        body.append(f"| {spec['entries'][i]} | {status_word(rec['status'])} | {prog} | {score_str(rec) or '-'} | {completed_str(rec) or '-'} | {m2['siteUrl']} |")
    body.append("")
    return "\n".join(body)

created = []
used_ids = {"ANIME": set(), "MANGA": set()}

for typ, base in (("ANIME", ANIME_DIR), ("MANGA", MANGA_DIR)):
    base.mkdir(parents=True, exist_ok=True)
    ids = by_media(typ)
    for fname, spec in FRANCHISES[typ].items():
        content = gen_franchise(fname, spec, typ)
        (base / fname).write_text(content, encoding="utf-8")
        used_ids[typ].update(spec["entries"])
        created.append(str(base / fname))
    for mid, entries in ids.items():
        if mid in used_ids[typ]:
            continue
        m = entries[0]["media"]
        fname = FILENAME_OVERRIDES.get(typ, {}).get(mid) or sanitize(title_of(m)) + ".md"
        p = base / fname
        p.write_text(gen_standalone(mid, entries, typ), encoding="utf-8")
        used_ids[typ].add(mid)
        created.append(str(p))

# cross-link anime <-> manga notes that share the same filename (same franchise)
anime_files = {p.name for p in ANIME_DIR.glob("*.md")}
manga_files = {p.name for p in MANGA_DIR.glob("*.md")}
for name in sorted(anime_files & manga_files):
    anime_p, manga_p = ANIME_DIR / name, MANGA_DIR / name
    for p, other in ((anime_p, manga_p), (manga_p, anime_p)):
        text = p.read_text(encoding="utf-8")
        label = "Manga" if p.parent == ANIME_DIR else "Anime"
        if "## Related" not in text:
            text = text.rstrip() + f"\n\n## Related\n\n[[{other.stem}]] ({label})\n"
            p.write_text(text, encoding="utf-8")

# parts that previously had their own note get folded into the franchise note -> stub them
ova = ANIME_DIR / "JoJo's Bizarre Adventure (OVA).md"
if ova.exists():
    ova.write_text("---\nTitle: JoJo's Bizarre Adventure (OVA)\nType: OVA\n---\n\n"
                   "Folded into [[JoJo's Bizarre Adventure]] (OVA 1993 / OVA 2000 parts).\n", encoding="utf-8")
    created.append(str(ova))

missing = (set(by_media("ANIME")) | set(by_media("MANGA"))) - used_ids["ANIME"] - used_ids["MANGA"]
print(f"notes written: {len(created)}")
print(f"media ids not covered: {sorted(missing)}")
