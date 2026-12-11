"""Gather the enemies of every Classic dungeon from Wowhead Classic into one JSON file.

Dev tool, not shipped. For each dungeon zone it reads the zone page's NPC list (enUS and deDE names, level range,
classification, creature type) and each enemy's NPC page (model id). Bosses are a guess (see guess_bosses) and are
reviewed by hand in the output before any data file is generated from it.

Every page is cached in <cache dir> (default: a folder next to out.json), so a run that the site stops (HTTP 403/429)
resumes where it stopped. It waits PAUSE seconds between requests and backs off on a refusal.

Usage: python -I tools/dungeon_roster.py <out.json> [--cache <dir>] [zone id ...]
"""
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

BASE = "https://www.wowhead.com/classic"
AGENT = "Mozilla/5.0"
PAUSE = 3.0  # seconds between two requests
BACKOFF = (60, 300, 900)  # seconds to wait after a refusal, then give up
CACHE = None

# Wowhead Classic zone id -> short key. Dungeons first, raids after.
DUNGEONS = {
    2437: "ragefire", 1581: "deadmines", 718: "wailing", 209: "shadowfang", 719: "blackfathom", 717: "stockade",
    721: "gnomeregan", 491: "razorfenkraul", 796: "scarlet", 722: "razorfendowns", 1337: "uldaman",
    1176: "zulfarrak", 2100: "maraudon", 1477: "sunkentemple", 1584: "blackrockdepths", 1583: "blackrockspire",
    2557: "diremaul", 2057: "scholomance", 2017: "stratholme",
}
RAIDS = {2717: "moltencore", 2159: "onyxia", 2677: "blackwing", 1977: "zulgurub", 3429: "aq20", 3428: "aq40",
         3456: "naxxramas"}

CLASSIFICATION = {0: "normal", 1: "elite", 2: "rareelite", 3: "worldboss", 4: "rare"}


def fetch(url):
    path = os.path.join(CACHE, hashlib.sha1(url.encode()).hexdigest() + ".html")
    if os.path.exists(path):
        with open(path, encoding="utf-8") as handle:
            return handle.read()
    for wait in BACKOFF + (None,):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": AGENT})
            with urllib.request.urlopen(request, timeout=30) as response:
                text = response.read().decode("utf-8", "replace")
            break
        except urllib.error.HTTPError as error:
            if error.code not in (403, 429) or wait is None:
                raise
            print(f"refused ({error.code}) at {url}, waiting {wait} s", file=sys.stderr)
            time.sleep(wait)
    time.sleep(PAUSE)
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)
    return text


def npc_list(html):
    match = re.search(r"id: 'npcs'.*?data: (\[.*?\])\}\);", html, re.S)
    return json.loads(match.group(1)) if match else []


def model_id(npc):
    html = fetch(f"{BASE}/npc={npc}")
    match = re.search(r"&quot;displayId&quot;:(\d+)", html)
    return int(match.group(1)) if match else None


def guess_bosses(enemies):
    """An elite (or better) of one fixed level above the highest trash level, or any worldboss, is a boss guess."""
    trash = [e["hi"] for e in enemies if e["lo"] != e["hi"] and e["cls"] != "normal" and e["hi"] is not None]
    top = max(trash) if trash else 0
    for enemy in enemies:
        enemy["boss"] = enemy["cls"] == "worldboss" or (
            enemy["cls"] != "normal" and enemy["lo"] == enemy["hi"] and (enemy["hi"] or 0) > top)


def zone(zone_id, key):
    english = npc_list(fetch(f"{BASE}/zone={zone_id}"))
    german = {n["id"]: n["name"] for n in npc_list(fetch(f"{BASE}/de/zone={zone_id}"))}
    enemies = []
    for n in english:
        # only enemies of this zone alone: drops summons, pets and NPCs found in several zones
        if n.get("location") != [zone_id] or n.get("react") not in ([-1, -1], None):
            continue
        enemies.append({"npc": n["id"], "n": {"enUS": n["name"], "deDE": german.get(n["id"])},
                        "lo": n.get("minlevel"), "hi": n.get("maxlevel"),
                        "cls": CLASSIFICATION.get(n.get("classification"), "normal"), "ty": n.get("type"),
                        "tag": n.get("tag")})
    guess_bosses(enemies)
    for enemy in enemies:
        enemy["disp"] = model_id(enemy["npc"])
    print(f"{key}: {len(enemies)} enemies, {sum(e['boss'] for e in enemies)} boss guesses", file=sys.stderr)
    return {"zone": zone_id, "key": key, "raid": zone_id in RAIDS, "enemies": enemies}


def main(argv):
    global CACHE
    out, rest = argv[1], argv[2:]
    CACHE = os.path.join(os.path.dirname(os.path.abspath(out)), "wowhead-cache")
    if rest[:1] == ["--cache"]:
        CACHE, rest = rest[1], rest[2:]
    os.makedirs(CACHE, exist_ok=True)
    wanted = [int(z) for z in rest] or list(DUNGEONS) + list(RAIDS)
    names = {**DUNGEONS, **RAIDS}
    result = [zone(z, names[z]) for z in wanted]
    with open(out, "w", encoding="utf-8") as handle:
        json.dump(result, handle, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main(sys.argv)
