"""Generate Core/Data/DungeonData.lua: the bosses of every Classic dungeon in fighting order, and its trash.

Dev tool, not shipped. Inputs:
- the Wowhead Classic roster from tools/dungeon_roster.py (enemies per dungeon: names enUS/deDE, levels,
  classification, creature type, model id) and its page cache (bosses the roster's hostile-only filter dropped, such
  as neutral ones, are read from the cached zone list; their model from their NPC page, fetched once);
- BOSSES below: the reviewed boss list (order and NPC ids), checked against the roster and, when given, the Wowpedia
  encounter database of tools/encounter_db.py.

Writes the Lua data file and a review report (Markdown) of every boss with its sources and the checks.

Usage: python -I tools/dungeon_data.py <roster.json> <out.lua> --cache <wowhead cache dir>
           [--encounters <encounters.sqlite>] [--report <bosses.md>]
"""
import json
import os
import re
import sqlite3
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dungeon_roster  # noqa: E402  (same folder; its cached fetch)

DATA_VERSION = 1

# Wowhead Classic zone id and WoW instance id (GetInstanceInfo, the same as Wowpedia's InstanceID) per dungeon key.
ZONES = {key: zone for zone, key in dungeon_roster.DUNGEONS.items()}
INSTANCES = {
    "ragefire": 389, "deadmines": 36, "wailing": 43, "shadowfang": 33, "blackfathom": 48, "stockade": 34,
    "gnomeregan": 90, "razorfenkraul": 47, "scarlet": 189, "razorfendowns": 129, "uldaman": 70, "zulfarrak": 209,
    "maraudon": 349, "sunkentemple": 109, "blackrockdepths": 230, "blackrockspire": 229, "diremaul": 429,
    "scholomance": 289, "stratholme": 329,
}

# The reviewed boss list: NPC ids in fighting order. Notes on every choice the sources leave open are in NOTES.
BOSSES = {
    "ragefire": [11517, 11520, 11518, 11519],
    "wailing": [3653, 3671, 3669, 3670, 3674, 3673, 5775, 3654],
    "deadmines": [644, 643, 1763, 646, 647, 645, 639],
    "shadowfang": [3914, 3886, 3887, 4278, 4279, 4274, 3927, 4275],
    "blackfathom": [4887, 4831, 6243, 12902, 12876, 4830, 4832, 4829],
    "stockade": [1696, 1666, 1717, 1716, 1663, 1720],
    "gnomeregan": [7361, 7079, 6235, 6229, 7800],
    "razorfenkraul": [6168, 4424, 4428, 4420, 4422, 4421],
    "scarlet": [3983, 4543, 3974, 6487, 3975, 4542, 3976, 3977],
    "razorfendowns": [7355, 7357, 8567, 7354, 7358],
    "uldaman": [6910, 6906, 7228, 7023, 7206, 7291, 4854, 2748],
    "zulfarrak": [8127, 7272, 7271, 7795, 7273, 7796, 7275, 7267],
    "maraudon": [13282, 12258, 12236, 12225, 12203, 13601, 13596, 12201],
    "sunkentemple": [8580, 5721, 5720, 5710, 5719, 5722, 8443, 5709],
    "blackrockdepths": [9018, 9025, 9319, 9027, 9024, 9017, 9041, 9056, 9016, 9033, 8983, 9537, 9502, 9543, 9499,
                        9156, 9039, 9938, 9019],
    "blackrockspire": [9196, 9236, 9237, 10596, 10584, 9736, 10268, 10220, 9568, 9816, 10264, 10429, 10430, 10363],
    "diremaul": [11490, 13280, 14327, 11492, 11489, 11488, 11487, 11496, 11486, 14326, 14322, 14321, 14323, 14325,
                 14324, 11501],
    "scholomance": [10506, 10503, 11622, 10433, 10432, 10508, 10505, 11261, 10901, 10507, 10504, 10502, 1853],
    "stratholme": [10516, 10558, 10808, 11032, 10997, 10811, 10813, 10436, 10437, 10438, 10435, 10439, 10440],
}

NOTES = {
    "scarlet": "one instance id for all four wings: one list in wing order (Graveyard, Library, Armory, Cathedral).",
    "diremaul": "one instance id for all three wings: one list in wing order (East, West, North).",
    "blackrockspire": "Lower and Upper Blackrock Spire share the instance id: one list, Lower first.",
    "blackrockdepths": "Ring of Law (random champion) -> Gorosh the Dervish; The Seven -> Doom'rel, their leader.",
    "uldaman": "The Lost Dwarves -> Baelog; Obsidian Sentinel added (Classic boss without an encounter row).",
    "stratholme": "Balnazzar 10813 (Grand Crusader Dathrohan 10812 is his disguise); Baron Rivendare 10440 (the "
                  "Wowpedia page names the later 45412).",
    "stockade": "no Classic encounter rows: the Classic bosses from Wowhead, Bruegal Ironknuckle (rare) last.",
    "scholomance": "no Classic encounter rows: the Classic bosses from Wowhead, Darkmaster Gandling last.",
    "razorfendowns": "Ragglesnout (rare) added before Amnennar.",
    "sunkentemple": "Atal'alarion added (Classic boss without an encounter row).",
    "blackfathom": "Baron Aquanis added (the Fathom Stone boss).",
}

NAME = re.compile(r"<title>(.*?) - Zone - (?:Classic World of Warcraft|World of Warcraft: Classic)</title>")
MAXIMUM_LEVEL = 63  # a known level is never above this in Classic dungeons
ROSTER_CLASS = {"normal", "elite"}  # trash for boss teams: no rares, no bosses


def german_zone_name(zone):
    match = NAME.search(dungeon_roster.fetch(f"{dungeon_roster.BASE}/de/zone={zone}"))
    return match.group(1) if match else None


def english_zone_name(zone):
    match = NAME.search(dungeon_roster.fetch(f"{dungeon_roster.BASE}/zone={zone}"))
    return match.group(1) if match else None


def missing_enemy(zone, npc):
    """A boss the roster dropped (neutral, or not only in this zone): read it from the cached zone lists."""
    english = {n["id"]: n for n in dungeon_roster.npc_list(dungeon_roster.fetch(f"{dungeon_roster.BASE}/zone={zone}"))}
    german = {n["id"]: n["name"] for n in
              dungeon_roster.npc_list(dungeon_roster.fetch(f"{dungeon_roster.BASE}/de/zone={zone}"))}
    raw = english.get(npc)
    if not raw:
        return None
    return {"npc": npc, "n": {"enUS": raw["name"], "deDE": german.get(npc)}, "lo": raw.get("minlevel"),
            "hi": raw.get("maxlevel"), "cls": dungeon_roster.CLASSIFICATION.get(raw.get("classification"), "normal"),
            "ty": raw.get("type"), "disp": dungeon_roster.model_id(npc)}


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def names(n):
    parts = [f"{locale} = {lua_string(n[locale])}" for locale in ("deDE", "enUS") if n.get(locale)]
    return "{ " + ", ".join(parts) + " }"


def creature_line(e):
    fields = [f"npc = {e['npc']}", f"lo = {e['lo']}", f"hi = {e['hi']}", f"cls = {lua_string(e['cls'])}"]
    if e.get("disp"):
        fields.append(f"disp = {e['disp']}")
    if e.get("ty"):
        fields.append(f"ty = {e['ty']}")
    if e.get("hl"):
        fields.append("hl = 1")
    fields.append(f"n = {names(e['n'])}")
    return "        { " + ", ".join(fields) + " },"


def encounter_rows(db, instance):
    if not db:
        return []
    return db.execute("select e.encounter, e.name, b.npc from encounters e left join bosses b on b.page = e.page "
                      "where e.instance = ? and e.section = 'classic' order by e.encounter", (instance,)).fetchall()


def build(roster_path, db_path):
    roster = {z["key"]: z for z in json.load(open(roster_path, encoding="utf-8"))}
    db = sqlite3.connect(db_path) if db_path else None
    dungeons, creatures, report, problems = [], {}, [], []
    for key, boss_ids in BOSSES.items():
        zone = ZONES[key]
        enemies = {e["npc"]: e for e in roster[key]["enemies"]}
        bosses = []
        for npc in boss_ids:
            entry = enemies.get(npc) or missing_enemy(zone, npc)
            if not entry:
                problems.append(f"{key}: {npc} is not on the Wowhead zone list")
                continue
            entry = dict(entry, n={k: v for k, v in entry["n"].items() if v})
            if not entry["hi"] or entry["hi"] > MAXIMUM_LEVEL:  # Wowhead writes a "??" level as 9999
                entry["lo"] = entry["hi"] = None
            bosses.append(entry)
        known = [e["hi"] for e in bosses if e["hi"]]
        top = max(known) if known else None
        for entry in bosses:
            if entry["lo"] is None or entry["hi"] is None:  # a "??" level: the strongest boss's level, marked
                entry["lo"], entry["hi"], entry["hl"] = top, top, 1
        trash = sorted(e["npc"] for e in enemies.values() if e["npc"] not in boss_ids and e["cls"] in ROSTER_CLASS
                       and e.get("disp") and e.get("ty") and e["lo"] and e["hi"] and e["hi"] <= MAXIMUM_LEVEL
                       and not e.get("boss"))
        for npc in trash:
            e = enemies[npc]
            creatures[npc] = dict(e, n={k: v for k, v in e["n"].items() if v})
        for entry in bosses:
            creatures[entry["npc"]] = entry
        name = {"enUS": english_zone_name(zone), "deDE": german_zone_name(zone)}
        lows = [e["lo"] for e in bosses if e["lo"]]
        dungeons.append({"key": key, "instance": INSTANCES[key], "n": {k: v for k, v in name.items() if v},
                         "lo": min(lows) if lows else None, "hi": top, "bosses": [e["npc"] for e in bosses],
                         "trash": trash})
        # review report
        listed = set(boss_ids)
        rows = encounter_rows(db, INSTANCES[key])
        uncovered = [f"{enc} {nm}" + (f" ({npc})" if npc else "") for enc, nm, npc in rows if npc not in listed]
        report.append(f"\n## {key} (instance {INSTANCES[key]}): {name['enUS']} / {name['deDE']}\n")
        if key in NOTES:
            report.append(f"Note: {NOTES[key]}\n")
        report.append("| # | NPC | enUS | deDE | level | class | type | model |\n|---|---|---|---|---|---|---|---|")
        for i, e in enumerate(bosses, 1):
            level = f"{e['lo']}" if e['lo'] == e['hi'] else f"{e['lo']}-{e['hi']}"
            report.append(f"| {i} | {e['npc']} | {e['n'].get('enUS', '')} | {e['n'].get('deDE', '')} | "
                          f"{level}{' (??)' if e.get('hl') else ''} | {e['cls']} | {e['ty']} | {e['disp']} |")
            if not e.get("disp") or not e.get("ty") or e.get("ty") == 11:
                problems.append(f"{key}: boss {e['npc']} cannot field (model {e.get('disp')}, type {e.get('ty')})")
            if not e["n"].get("deDE"):
                problems.append(f"{key}: boss {e['npc']} has no German name")
        report.append(f"\nTrash for boss teams: {len(trash)} creatures. "
                      + (f"Wowpedia Classic encounters not matched by NPC id: {', '.join(uncovered)}."
                         if uncovered else ("Every Wowpedia Classic encounter is matched." if rows
                                            else "No Wowpedia Classic encounter rows.")))
    return dungeons, creatures, report, problems


def write_lua(path, dungeons, creatures):
    out = ["local addonName, addon = ...", "",
           "-- The Classic dungeons' bosses and trash: generated by tools/dungeon_data.py from Wowhead Classic and the",
           "-- reviewed boss list in that tool. Do not edit by hand: regenerate. DUNGEONS: per dungeon its key, instance",
           "-- id (GetInstanceInfo), names per client language, level range, bosses (npc ids in fighting order) and",
           "-- trash (npc ids for boss teams). CREATURES: one entry per npc id, the fields of Core/Data/CreatureData.lua",
           "-- (hl = 1: a \"??\" level, set to the dungeon's strongest boss level). Read by Core/Minigames/Dungeons.lua.",
           "addon.DungeonData = {", f"    DATA_VERSION = {DATA_VERSION},", "    DUNGEONS = {"]
    for d in dungeons:
        out.append(f"        {{ key = {lua_string(d['key'])}, instance = {d['instance']}, n = {names(d['n'])},"
                   f" lo = {d['lo']}, hi = {d['hi']},")
        out.append(f"            bosses = {{ {', '.join(map(str, d['bosses']))} }},")
        out.append(f"            trash = {{ {', '.join(map(str, d['trash']))} }} }},")
    out.append("    },")
    out.append("    CREATURES = {")
    out.extend(creature_line(creatures[npc]) for npc in sorted(creatures))
    out.append("    },")
    out.append("}")
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(out) + "\n")


def main(argv):
    args = argv[1:]
    options = {}
    for flag in ("--cache", "--encounters", "--report"):
        if flag in args:
            at = args.index(flag)
            options[flag] = args[at + 1]
            del args[at:at + 2]
    if len(args) != 2 or "--cache" not in options:
        print(__doc__, file=sys.stderr)
        return 2
    dungeon_roster.CACHE = options["--cache"]
    dungeons, creatures, report, problems = build(args[0], options.get("--encounters"))
    write_lua(args[1], dungeons, creatures)
    if "--report" in options:
        with open(options["--report"], "w", encoding="utf-8", newline="\n") as handle:
            handle.write("# Dungeon bosses: reviewed list (generated by tools/dungeon_data.py)\n\n"
                         "Order and NPC ids: `BOSSES` in the tool. Sources: Wowhead Classic zone lists and NPC pages "
                         "(names, levels, class, type, model), Wowpedia DungeonEncounterID (cross-check).\n"
                         "Type ids: 1 beast, 2 dragonkin, 3 demon, 4 elemental, 5 giant, 6 undead, 7 humanoid, "
                         "9 mechanical, 10 not specified.\n\n## Problems\n\n"
                         + ("\n".join(f"- {p}" for p in problems) if problems else "none") + "\n"
                         + "\n".join(report) + "\n")
    print(f"{len(dungeons)} dungeons, {sum(len(d['bosses']) for d in dungeons)} bosses, {len(creatures)} creatures, "
          f"{len(problems)} problems", file=sys.stderr)
    for p in problems:
        print("  " + p, file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
