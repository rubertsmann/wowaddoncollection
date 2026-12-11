"""Build a small SQLite database of dungeon encounters from Wowpedia's DungeonEncounterID page and the pages it links.

Dev tool, not shipped. Reads, through the MediaWiki API of wowpedia.fandom.com:
  1. DungeonEncounterID: both tables (Retail, Classic), columns ID, Name, Map, InstanceID, Patch.
  2. The linked pages of the kept rows (50 per request):
     - each boss page: its Npcbox (rank, race, creature type, gender, faction, level text, status) and the NPC id(s)
       from {{Elinks-NPC|<id>}};
     - each map page: its Infobox instance (type, level range, players, location, short name).

Every row is kept; `original` marks the rows without a patch value (encounters that no later patch added or changed),
and --original-only keeps only those. Per boss: abilities ({{abilities}} templates with the heading they stand under,
so a version's section can be told apart; from a "(tactics)" page when the boss page has none) and a numeric level
(a number or range, "??" as skull, "<Instance>+k" as the instance's highest level plus k; the exact Wowhead Classic
level when --roster knows the NPC).
This client is WoW Forever, so encounter ids can differ (Taragaman fired ENCOUNTER_START 2733 here; the wiki's Classic
table says 431). The InstanceID column is the id GetInstanceInfo gives (389 Ragefire Chasm, 229 Blackrock Spire, both
checked in game).

A boss page that points to its pre-rework version ("Rattlegore (Classic)") is read through that page. A boss without
any id on the wiki gets one from the Wowhead Classic roster by its exact English name (--roster, from
tools/dungeon_roster.py). Each boss row says where its id came from (npc_source).

Usage: python -I tools/encounter_db.py <out.sqlite> [--json <out.json>] [--cache <dir>] [--roster <roster.json>]
       [--original-only]
"""
import hashlib
import json
import os
import re
import sqlite3
import sys
import time
import urllib.parse
import urllib.request

API = "https://wowpedia.fandom.com/api.php"
INDEX_PAGE = "DungeonEncounterID"
AGENT = "GuildGamesDevTools/1.0 (offline data generator)"
PAUSE = 1.0          # seconds between two requests
BATCH = 50           # titles per request (the API's limit for anonymous reads)

ROW = re.compile(r"^\|\s*(\d+)\s*\|\|(.*?)\|\|(.*?)\|\|\s*(\d*)\s*\|\|(.*)$", re.M)
SECTION = re.compile(r"^==\s*([^=]+?)\s*==\s*$", re.M)
LINK = re.compile(r"\[\[:?([^\]|]+)(?:\|([^\]]*))?\]\]")


class Fetcher:
    def __init__(self, cache):
        self.cache = cache
        os.makedirs(cache, exist_ok=True)

    def get(self, params):
        params = dict(params, format="json", formatversion="2")
        url = API + "?" + urllib.parse.urlencode(params)
        path = os.path.join(self.cache, hashlib.sha1(url.encode()).hexdigest() + ".json")
        if os.path.exists(path):
            with open(path, encoding="utf-8") as handle:
                return json.load(handle)
        request = urllib.request.Request(url, headers={"User-Agent": AGENT})
        with urllib.request.urlopen(request, timeout=60) as response:
            data = json.loads(response.read().decode("utf-8"))
        time.sleep(PAUSE)
        with open(path, "w", encoding="utf-8") as handle:
            json.dump(data, handle)
        return data

    def wikitext(self, title):
        data = self.get({"action": "parse", "page": title, "prop": "wikitext", "redirects": "1"})
        return data["parse"]["wikitext"]

    def pages(self, titles):
        """{asked title: (resolved title, wikitext or None)} for many titles, following redirects."""
        result = {}
        titles = sorted(set(titles))
        for start in range(0, len(titles), BATCH):
            chunk = titles[start:start + BATCH]
            data = self.get({"action": "query", "prop": "revisions", "rvprop": "content", "rvslots": "main",
                             "redirects": "1", "titles": "|".join(chunk)})
            query = data.get("query", {})
            moved = {}
            for step in query.get("normalized", []) + query.get("redirects", []):
                moved[step["from"]] = step["to"]
            texts = {}
            for page in query.get("pages", []):
                revisions = page.get("revisions") or []
                texts[page["title"]] = revisions[0]["slots"]["main"]["content"] if revisions else None
            for title in chunk:
                final = title
                while final in moved:
                    final = moved[final]
                result[title] = (final, texts.get(final))
        return result


def link_target(cell):
    match = LINK.search(cell)
    if not match:
        return cell.strip() or None, cell.strip() or None
    target = match.group(1).strip()
    return target, (match.group(2) or target).strip()


def encounter_rows(text):
    rows = []
    parts = SECTION.split(text)
    for section, body in zip(parts[1::2], parts[2::2]):
        for encounter, name, mapping, instance, patch in ROW.findall(body):
            page, label = link_target(name)
            map_page, map_label = link_target(mapping)
            rows.append({"section": section.lower(), "encounter": int(encounter), "name": label, "page": page,
                         "map": map_label, "map_page": map_page, "instance": int(instance) if instance else None,
                         "patch": patch.strip() or None})
    return rows


def templates(text, names):
    """Every template named one of `names` (case-insensitive) in `text`: (offset, positional args, named args), with
    nested templates and links kept inside the values."""
    if not text:
        return []
    wanted = [name.lower() for name in names]
    found, index = [], 0
    while True:
        start = text.find("{{", index)
        if start < 0:
            return found
        head = re.match(r"\{\{\s*([^|{}\n]+?)\s*(?:\||\}\}|\n)", text[start:])
        depth, cursor = 0, start
        while cursor < len(text):
            if text.startswith("{{", cursor):
                depth, cursor = depth + 1, cursor + 2
            elif text.startswith("}}", cursor):
                depth, cursor = depth - 1, cursor + 2
                if depth == 0:
                    break
            else:
                cursor += 1
        if head and head.group(1).strip().lower() in wanted:
            body, pieces, current, level = text[start + 2:cursor - 2], [], "", 0
            position = 0
            while position < len(body):
                pair = body[position:position + 2]
                if pair in ("{{", "[["):
                    level, current, position = level + 1, current + pair, position + 2
                    continue
                if pair in ("}}", "]]"):
                    level, current, position = level - 1, current + pair, position + 2
                    continue
                if body[position] == "|" and level == 0:
                    pieces.append(current)
                    current = ""
                else:
                    current += body[position]
                position += 1
            pieces.append(current)
            positional, named = [], {}
            for piece in pieces[1:]:
                key = re.match(r"^\s*([\w -]+?)\s*=(.*)$", piece, re.S)
                if key:
                    named[key.group(1).strip().lower()] = key.group(2).strip()
                else:
                    positional.append(piece.strip())
            found.append((start, positional, named))
            index = start + 2
        else:
            index = start + 2


def template_fields(text, names):
    """The named fields of the first template named one of `names`, or None."""
    for name in names:
        hits = templates(text, [name])
        if hits:
            return hits[0][2]
    return None


def headings(text):
    """[(offset, level, heading)] of every == heading == in page order."""
    return [(match.start(), len(match.group(1)), plain(match.group(2)))
            for match in re.finditer(r"^(==+)\s*(.+?)\s*==+\s*$", text or "", re.M)]


def abilities(text):
    """Every {{abilities|Name|Description|type=..}} of a page with the heading path it stands under."""
    marks, result = headings(text), []
    for offset, positional, named in templates(text, ["abilities", "ability"]):
        path = {}
        for at, level, heading in marks:
            if at > offset:
                break
            path = {key: value for key, value in path.items() if key < level}
            path[level] = heading or ""
        result.append({"name": plain(positional[0]) if positional else None,
                       "description": plain(positional[1]) if len(positional) > 1 else None,
                       "kind": plain(named.get("type")), "image": plain(named.get("image")),
                       "section": " > ".join(path[level] for level in sorted(path))})
    return result


def level_range(text):
    """(low, high) from a level text such as "34", "52 - 61", "60+", "Detention Block: 47-57 ..." (first range)."""
    if not text:
        return None, None
    match = re.search(r"(\d+)\s*(?:-|–|to)\s*(\d+)", text)
    if match:
        return int(match.group(1)), int(match.group(2))
    match = re.search(r"(\d+)", text)
    return (int(match.group(1)), int(match.group(1))) if match else (None, None)


def boss_level(raw, instance_levels):
    """(low, high, skull, how) from an Npcbox level: a number or range, "??"/"Boss" (skull), or "<Instance>[+k]":
    the instance's highest level plus k (the wiki's level template for a dungeon boss)."""
    if not raw:
        return None, None, 0, None
    text = re.sub(r"\{\{\s*level\s*\|([^{}]*)\}\}", lambda match: match.group(1).replace("|", " "), raw, flags=re.I)
    text = plain(text) or ""
    if re.fullmatch(r"\s*(\?\?|boss)\s*", text, re.I):
        return None, None, 1, "skull"
    if re.match(r"^\s*\d", text):
        low, high = level_range(text)
        return low, high, 0, "number"
    match = re.match(r"^(.*?)\s*(?:\+\s*(\d+))?\s*$", text)
    base, offset = match.group(1).strip(), int(match.group(2) or 0)
    low, high = instance_levels.get(base.lower(), (None, None))
    if high is None:
        return None, None, 0, "instance " + base + " (no level)"
    return high + offset, high + offset, 0, "instance " + base + (f"+{offset}" if offset else "")


def tactics_pages(title, text):
    """The strategy pages a boss page points to, e.g. "Ragnaros (tactics)"."""
    if not text:
        return []
    return sorted(set(re.findall(r"(" + re.escape(title) + r" \([^)]*tactics\))", text, re.I)))


def plain(value):
    """Wiki markup to plain text: links to their label, templates and tags dropped."""
    if value is None:
        return None
    value = LINK.sub(lambda match: (match.group(2) or match.group(1)).strip(), value)
    value = re.sub(r"\{\{[^{}]*\}\}", "", value)
    value = re.sub(r"<[^>]+>", " ", value)
    value = re.sub(r"\s+", " ", value).strip()
    return value or None


def npc_ids(text):
    """The NPC ids of every {{Elinks-NPC...|id|id|loc1=...}} template (Elinks-NPC, -NPC3, -NPC/cr, ...), each with the
    location the page gives for it (locN belongs to the N-th id), in page order."""
    if not text:
        return []
    found = []
    for args in re.findall(r"\{\{\s*Elinks-NPC[^|{}]*\|([^{}]*)\}\}", text, re.I):
        ids, places = [], {}
        for arg in args.split("|"):
            arg = arg.strip()
            if arg.isdigit():
                ids.append(int(arg))
            else:
                match = re.match(r"loc(\d+)\s*=\s*(.*)$", arg, re.I)
                if match:
                    places[int(match.group(1))] = plain(match.group(2))
        found += [(npc, places.get(index + 1)) for index, npc in enumerate(ids)]
    return found


def pick_npc(found, map_names):
    """The id whose location names this map; else the lowest id (the original creature: later versions got new ids)."""
    if not found:
        return None
    wanted = [name.lower() for name in map_names if name]
    for npc, place in found:
        if place and any(place.lower() in name or name in place.lower() for name in wanted):
            return npc
    return min(npc for npc, _ in found)


def classic_pages(title, text):
    """Pages this boss page points to for its pre-rework version, e.g. "Rattlegore (Classic)"."""
    if not text:
        return []
    return sorted(set(re.findall(r"(" + re.escape(title) + r" \((?:Classic|original|old)\))", text, re.I)))


def roster_ids(path):
    """From tools/dungeon_roster.py output (Wowhead Classic): enUS name -> npc ids, and npc id -> the enemy entry
    (exact level range, classification, creature type id, model id)."""
    names, by_npc = {}, {}
    if not path:
        return names, by_npc
    with open(path, encoding="utf-8") as handle:
        for zone in json.load(handle):
            for enemy in zone["enemies"]:
                by_npc[enemy["npc"]] = dict(enemy, zone=zone["key"])
                name = (enemy.get("n") or {}).get("enUS")
                if name:
                    names.setdefault(name.lower(), set()).add(enemy["npc"])
    return names, by_npc


SCHEMA = """
CREATE TABLE instances (instance INTEGER, page TEXT PRIMARY KEY, name TEXT, short TEXT, type TEXT, level TEXT,
    level_low INTEGER, level_high INTEGER, players TEXT, location TEXT, found INTEGER);
CREATE TABLE encounters (section TEXT, encounter INTEGER, name TEXT, page TEXT, map TEXT, map_page TEXT,
    instance INTEGER, patch TEXT, original INTEGER, PRIMARY KEY (section, encounter));
CREATE TABLE bosses (page TEXT PRIMARY KEY, resolved TEXT, source_page TEXT, npc INTEGER, npc_source TEXT,
    npcs TEXT, rank TEXT, race TEXT, creature TEXT, gender TEXT, faction TEXT, status TEXT, level TEXT,
    level_low INTEGER, level_high INTEGER, skull INTEGER, level_source TEXT, wowhead_rank TEXT,
    wowhead_type INTEGER, wowhead_model INTEGER, found INTEGER);
CREATE TABLE abilities (boss_page TEXT, source_page TEXT, section TEXT, name TEXT, description TEXT, kind TEXT,
    image TEXT);
"""


def build(out, json_out, cache, original_only, roster=None):
    fetcher = Fetcher(cache)
    rows = encounter_rows(fetcher.wikitext(INDEX_PAGE))
    kept = [row for row in rows if not original_only or row["patch"] is None]
    boss_pages = fetcher.pages([row["page"] for row in kept if row["page"]])
    map_pages = fetcher.pages([row["map_page"] for row in kept if row["map_page"]])
    names, by_npc = roster_ids(roster)

    instances, instance_levels, by_page = [], {}, {}
    for row in kept:
        by_page.setdefault(row["map_page"], row["instance"])
    for page, (resolved, text) in sorted(map_pages.items()):
        box = template_fields(text, ["Infobox instance", "Instancebox", "Infobox zone"]) or {}
        low, high = level_range(plain(box.get("level")))
        name = plain(box.get("name")) or resolved
        for key in (page, resolved, name):
            instance_levels[key.lower()] = (low, high)
        instances.append({"instance": by_page.get(page), "page": page, "name": name, "short": plain(box.get("aka")),
                          "type": plain(box.get("type")), "level": plain(box.get("level")), "level_low": low,
                          "level_high": high, "players": plain(box.get("players")),
                          "location": plain(box.get("loc")), "found": text is not None})

    maps_of = {}
    for row in kept:
        maps_of.setdefault(row["page"], set()).update({row["map"], row["map_page"]})
    older, tactics = {}, {}
    for page, (resolved, text) in boss_pages.items():
        older[page] = classic_pages(resolved, text)
        tactics[page] = tactics_pages(resolved, text)
    older_pages = fetcher.pages([title for titles in older.values() for title in titles])
    tactics_text = fetcher.pages([title for titles in tactics.values() for title in titles])
    # a level text that names a place without a map row of its own (a zone): read that page's level once
    extra = set()
    for (resolved, text) in list(boss_pages.values()) + list(older_pages.values()):
        raw = (template_fields(text, ["Npcbox"]) or {}).get("level")
        base = re.match(r"^\s*([^\d?{][^+]*?)\s*(?:\+\s*\d+)?\s*$", plain(raw) or "")
        if base and base.group(1).lower() not in instance_levels and base.group(1).lower() != "boss":
            extra.add(base.group(1))
    for page, (resolved, text) in fetcher.pages(sorted(extra)).items():
        box = template_fields(text, ["Infobox instance", "Instancebox", "Infobox zone"]) or {}
        instance_levels[page.lower()] = level_range(plain(box.get("level")))

    bosses, ability_rows = [], []
    for page, (resolved, text) in sorted(boss_pages.items()):
        source_page, source_text = resolved, text
        map_names = maps_of.get(page, set())
        npc, source, found = None, None, []
        for other in older.get(page, []):
            other_title, other_text = older_pages.get(other, (None, None))
            other_found = npc_ids(other_text)
            if other_found:
                npc, source, found = pick_npc(other_found, map_names), "wiki " + other, other_found
                source_page, source_text = other_title, other_text
                break
        if npc is None:
            found = npc_ids(text)
            npc, source = pick_npc(found, map_names), "wiki"
        for name in (page, resolved):
            if npc is None and names.get(name.lower()):
                npc, source = min(names[name.lower()]), "wowhead roster"
        source = source if npc is not None else None
        box = template_fields(source_text, ["Npcbox"]) or template_fields(text, ["Npcbox"]) or {}
        low, high, skull, how = boss_level(box.get("level"), instance_levels)
        wowhead = by_npc.get(npc) or {}
        if wowhead.get("lo"):
            low, high, how = wowhead["lo"], wowhead["hi"], "wowhead classic"
        found_abilities = [dict(item, source_page=source_page) for item in abilities(source_text)]
        if not found_abilities and source_page != resolved:
            found_abilities = [dict(item, source_page=resolved) for item in abilities(text)]
        if not found_abilities:
            # every strategy page is read (one per version, e.g. Molten Core and Firelands); source_page tells them apart
            for title in tactics.get(page, []):
                tactic_title, tactic_text = tactics_text.get(title, (title, None))
                found_abilities += [dict(item, source_page=tactic_title) for item in abilities(tactic_text)]
        for item in found_abilities:
            ability_rows.append(dict(item, boss_page=page))
        bosses.append({"page": page, "resolved": resolved, "source_page": source_page, "npc": npc,
                       "npc_source": source, "npcs": [value for value, _ in found],
                       "rank": plain(box.get("type")), "race": plain(box.get("race")),
                       "creature": plain(box.get("creature")), "gender": plain(box.get("gender")),
                       "faction": plain(box.get("faction")), "status": plain(box.get("status")),
                       "level": plain(box.get("level")), "level_low": low, "level_high": high, "skull": skull,
                       "level_source": how, "wowhead_rank": wowhead.get("cls"), "wowhead_type": wowhead.get("ty"),
                       "wowhead_model": wowhead.get("disp"), "abilities": len(found_abilities),
                       "found": text is not None})

    if os.path.exists(out):
        os.remove(out)
    connection = sqlite3.connect(out)
    connection.executescript(SCHEMA)
    connection.executemany("INSERT OR REPLACE INTO encounters VALUES (?,?,?,?,?,?,?,?,?)",
                           [(r["section"], r["encounter"], r["name"], r["page"], r["map"], r["map_page"],
                             r["instance"], r["patch"], int(r["patch"] is None)) for r in kept])
    columns = ["page", "resolved", "source_page", "npc", "npc_source", "npcs", "rank", "race", "creature", "gender",
               "faction", "status", "level", "level_low", "level_high", "skull", "level_source", "wowhead_rank",
               "wowhead_type", "wowhead_model", "found"]
    connection.executemany(f"INSERT INTO bosses VALUES ({','.join('?' * len(columns))})",
                           [tuple(json.dumps(b[c]) if c == "npcs" else (int(b[c]) if c == "found" else b[c])
                                  for c in columns) for b in bosses])
    connection.executemany("INSERT INTO abilities VALUES (?,?,?,?,?,?,?)",
                           [(a["boss_page"], a["source_page"], a["section"], a["name"], a["description"], a["kind"],
                             a["image"]) for a in ability_rows])
    connection.executemany("INSERT INTO instances VALUES (?,?,?,?,?,?,?,?,?,?,?)",
                           [(i["instance"], i["page"], i["name"], i["short"], i["type"], i["level"], i["level_low"],
                             i["level_high"], i["players"], i["location"], int(i["found"])) for i in instances])
    connection.commit()
    connection.close()
    if json_out:
        with open(json_out, "w", encoding="utf-8") as handle:
            json.dump({"source": API + " page " + INDEX_PAGE,
                       "kept": "no patch value" if original_only else "all rows (original = no patch value)",
                       "encounters": kept, "bosses": bosses, "abilities": ability_rows, "instances": instances},
                      handle, ensure_ascii=False, indent=1)
    count = lambda test: sum(1 for b in bosses if test(b))
    print(f"{len(rows)} encounter rows, {len(kept)} kept, {len(bosses)} boss pages: "
          f"{count(lambda b: b['npc'])} with an npc id, {count(lambda b: b['level_low'] or b['skull'])} with a level, "
          f"{count(lambda b: b['abilities'])} with abilities ({len(ability_rows)} abilities); "
          f"{len(instances)} instances", file=sys.stderr)


def main(argv):
    args = argv[1:]
    if not args or args[0].startswith("--"):
        print(__doc__, file=sys.stderr)
        return 2
    out, rest = args[0], args[1:]
    json_out, cache, original_only = None, os.path.join(os.path.dirname(os.path.abspath(out)), "wiki-cache"), False
    roster = None
    while rest:
        flag = rest.pop(0)
        if flag == "--json":
            json_out = rest.pop(0)
        elif flag == "--cache":
            cache = rest.pop(0)
        elif flag == "--roster":
            roster = rest.pop(0)
        elif flag == "--original-only":
            original_only = True
        else:
            print("unknown option " + flag, file=sys.stderr)
            return 2
    build(out, json_out, cache, original_only, roster)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
