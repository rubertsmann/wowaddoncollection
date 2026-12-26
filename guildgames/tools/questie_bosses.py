"""Export the likely bosses of the Forever dungeons from an installed QuestieDB addon, for review.

Dev tool, not shipped. Reads three files of the addon folder and nothing else (no network, no game client):
- QuestieDB_Forever.toc: the baked database (metadata lines holding Base64 CBOR; static corrections are folded in);
- support/Forever/Zones/dungeons.lua: zone id, name, sub zones and entrance per dungeon;
- support/Forever/Zones/instanceIdToAreaId.lua: instance id (GetInstanceInfo) per zone id.

QuestieDB marks no NPC as a dungeon boss, so bosses are inferred from their loot. "Signature loot" is a weapon or an
armor piece that at most SHARED NPCs in the whole database drop. The evidence of every candidate is exported with it:
  strong: at least STRONG_ITEMS signature pieces;
  weak:   one signature piece, a rare or boss rank, or a kill objective of a quest of this dungeon with a unique name.
--calibrate measures the rule against the reviewed Classic list (BOSSES in tools/dungeon_data.py).

QuestieDB knows no fighting order, creature type or model, and mostly no level for the new dungeons. Those fields are
null in the export and named in "missing": a dungeon needs them before it can enter Core/Data/DungeonData.lua.

LICENSE: QuestieDB asks to treat its data as "all rights reserved" when in doubt. The export is review material: it
stays out of git (tools/out/) and out of the addon. The same input gives byte-identical output.

Usage: python -I tools/questie_bosses.py <QuestieDB addon folder> [--out <dir>] [--zone <zone id>]... [--calibrate]
"""
import argparse
import base64
import hashlib
import json
import os
import re
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
FIRST_FOREVER_ZONE = 15000  # zone ids above this are not in Classic
SHARED = 3  # an item that more NPCs drop is a zone or world drop
STRONG_ITEMS = 2
MAXIMUM_LEVEL = 63  # a "??" level is stored as 9999
RANKS = {None: "normal", 0: "normal", 1: "elite", 2: "rareelite", 3: "worldboss", 4: "rare"}
BOSS_RANKS = {"rareelite", "worldboss", "rare"}
EQUIPMENT = {2: "weapon", 4: "armor"}  # item class ids
# Field numbers of src/meta/*Meta.lua. check_schema compares them, so a changed schema stops the export.
FIELDS = {
    "npc": {"name": 1, "minLevel": 4, "maxLevel": 5, "rank": 6, "spawns": 7, "zoneID": 9},
    "item": {"name": 1, "npcDrops": 2, "itemLevel": 9, "requiredLevel": 10, "class": 12},
    "quest": {"name": 1, "objectives": 10, "zoneOrSort": 17},
}


class ExportError(Exception):
    pass


def read_text(folder, *parts):
    path = os.path.join(folder, *parts)
    try:
        with open(path, encoding="utf-8") as handle:
            return handle.read()
    except OSError as error:
        raise ExportError(f"cannot read {'/'.join(parts)}: {error.strerror}") from None


def decode_cbor(data):
    """The CBOR subset the database uses: integers, strings, arrays, maps, floats, booleans, null."""
    at = 0

    def take(count):
        nonlocal at
        if at + count > len(data):
            raise ExportError("truncated CBOR value")
        part = data[at:at + count]
        at += count
        return part

    def value():
        head = take(1)[0]
        major, info = head >> 5, head & 31
        if major == 7:
            if info in (20, 21, 22, 23):
                return {20: False, 21: True}.get(info)
            if info not in (25, 26, 27):
                raise ExportError(f"unknown CBOR simple value {info}")
            size, code = {25: (2, ">e"), 26: (4, ">f"), 27: (8, ">d")}[info]
            return struct.unpack(code, take(size))[0]
        if info > 27:
            raise ExportError(f"unknown CBOR length {info}")
        length = info if info < 24 else int.from_bytes(take(1 << (info - 24)), "big")
        if major == 0:
            return length
        if major == 1:
            return -1 - length
        if major == 2:
            return take(length).decode("utf-8", "replace")
        if major == 3:
            return take(length).decode("utf-8")
        if major == 4:
            return [value() for _ in range(length)]
        if major == 5:
            result = {}
            for _ in range(length):
                key = value()
                result[key] = value()
            return result
        raise ExportError("unexpected CBOR tag")

    result = value()
    if at != len(data):
        raise ExportError("trailing bytes after a CBOR value")
    return result


def as_map(value):
    """The encoder writes a Lua table with the keys 1..n as an array: give both forms the same shape."""
    if isinstance(value, dict):
        return value
    return {index: entry for index, entry in enumerate(value or [], 1) if entry is not None}


def level(value):
    return value if value and value <= MAXIMUM_LEVEL else None


class Database:
    def __init__(self, folder):
        text = read_text(folder, "QuestieDB_Forever.toc")
        self.sha256 = hashlib.sha256(text.encode("utf-8")).hexdigest()
        self.meta = dict(re.findall(r"^## ([^:\n]+): ?(.*)$", text, re.M))
        if self.meta.get("X-Mode") != "baked":
            raise ExportError("this QuestieDB is not a packaged (baked) release")
        self.ids = {kind: self.block(f"X-{kind}-IDS") for kind in ("Quest", "Npc", "Item", "Object")}

    def stored(self, key):
        value = self.meta.get(key)
        chunks = re.fullmatch(r"~(\d+)~", value or "")
        if chunks:
            try:
                return "".join(self.meta[f"{key}-{part}"] for part in range(1, int(chunks.group(1)) + 1))
            except KeyError as missing:
                raise ExportError(f"missing database part {missing}") from None
        return value

    def block(self, key):
        stored = self.stored(key)
        if stored is None:
            raise ExportError(f"missing database block {key}")
        return decode_cbor(zlib.decompress(base64.b64decode(stored)))

    def record(self, kind, npc):
        """One record: its simple fields (row S) and its list fields (one line each), by field number."""
        def part(suffix):
            stored = self.stored(f"X-{kind}-{npc}-{suffix}")
            return None if stored is None else decode_cbor(base64.b64decode(stored))

        row = as_map(part("S"))
        present = row.pop("p", 0) or 0
        for field in range(1, present.bit_length() + 1):
            if present >> (field - 1) & 1:
                row[field] = part(field)
        return row

    def records(self, kind):
        return {npc: self.record(kind, npc) for npc in self.ids[kind]}

    def german_names(self):
        columns = as_map(self.block("X-l10n-deDE-Npc"))
        names = as_map(columns.get(1))
        return {npc: names.get(index) for index, npc in enumerate(self.ids["Npc"], 1)
                if isinstance(names.get(index), str)}


def check_schema(folder):
    for kind, fields in FIELDS.items():
        text = read_text(folder, "src", "meta", f"{kind}Meta.lua")
        for name, number in fields.items():
            if not re.search(rf"\['{name}'\] = {number},", text):
                raise ExportError(f"{kind}Meta.lua: field {name} is no longer number {number}; update FIELDS")


def read_dungeons(folder):
    """zone id -> name, sub zones, entrances and instance id, from the two Lua tables."""
    # the later "if Expansions.Current >= ..." blocks are for other game versions
    base = read_text(folder, "support", "Forever", "Zones", "dungeons.lua").split("\nif ")[0]
    dungeons = {}
    entry = re.compile(r'^\s*\[(\d+)\] = \{"([^"]*)",\s*(nil|\{[\d,\s]*\}),\s*(\d+),\s*\{(.*?)\}\}', re.M)
    for zone, name, subs, _, entrances in entry.findall(base):
        dungeons[int(zone)] = {
            "name": name, "instance": None, "zones": {int(zone), *map(int, re.findall(r"\d+", subs))},
            "entrances": [{"zone": int(z), "x": float(x), "y": float(y)} for z, x, y in
                          re.findall(r"\{\s*(\d+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)", entrances)]}
    if not dungeons:
        raise ExportError("no dungeon found in dungeons.lua; its format has changed")
    instances = read_text(folder, "support", "Forever", "Zones", "instanceIdToAreaId.lua")
    for instance, zone in re.findall(r"^\s*\[(\d+)\] = (\d+),", instances, re.M):
        if int(zone) in dungeons:
            dungeons[int(zone)]["instance"] = int(instance)
    return dungeons


class Exporter:
    def __init__(self, database):
        npc, item, quest = FIELDS["npc"], FIELDS["item"], FIELDS["quest"]
        self.npcs, self.german = database.records("Npc"), database.german_names()
        self.zones, self.loot, self.objectives = {}, {}, {}
        self.name_count = {}
        for ident, row in self.npcs.items():
            for zone in {row.get(npc["zoneID"]), *as_map(row.get(npc["spawns"]))} - {None, 0}:
                self.zones.setdefault(zone, set()).add(ident)
            name = row.get(npc["name"])
            self.name_count[name] = self.name_count.get(name, 0) + 1
        for ident, row in database.records("Item").items():
            droppers = row.get(item["npcDrops"]) or []
            if row.get(item["class"]) in EQUIPMENT and 0 < len(droppers) <= SHARED:
                piece = {"item": ident, "name": row.get(item["name"]), "kind": EQUIPMENT[row[item["class"]]],
                         "itemLevel": row.get(item["itemLevel"]), "requiredLevel": row.get(item["requiredLevel"])}
                for dropper in droppers:
                    self.loot.setdefault(dropper, []).append(piece)
        for ident, row in database.records("Quest").items():
            for target in as_map(as_map(row.get(quest["objectives"])).get(1)).values():
                self.objectives.setdefault(as_map(target).get(1), []).append(
                    {"quest": ident, "name": row.get(quest["name"]), "zone": row.get(quest["zoneOrSort"])})

    def candidate(self, ident, zones):
        fields, row = FIELDS["npc"], self.npcs[ident]
        name, rank = row.get(fields["name"]) or "", RANKS.get(row.get(fields["rank"]), "normal")
        if name.startswith("["):  # "[DNT] Kill Credit": a helper, not a creature
            return None
        loot = sorted(self.loot.get(ident, []), key=lambda piece: piece["item"])
        quests = [q for q in self.objectives.get(ident, []) if q["zone"] in zones]
        evidence = []
        if loot:
            evidence.append(f"{len(loot)} signature item{'s' if len(loot) > 1 else ''}")
        if rank in BOSS_RANKS:
            evidence.append(f"rank {rank}")
        if quests and rank != "normal" and self.name_count[name] == 1:
            evidence.append("quest kill")
        if not evidence:
            return None
        return {"npc": ident, "n": {"enUS": name, "deDE": self.german.get(ident)},
                "confidence": "strong" if len(loot) >= STRONG_ITEMS else "weak", "evidence": evidence,
                "lo": level(row.get(fields["minLevel"])), "hi": level(row.get(fields["maxLevel"])), "cls": rank,
                "loot": loot, "quests": sorted(({"quest": q["quest"], "name": q["name"]} for q in quests),
                                               key=lambda q: q["quest"])}

    def dungeon(self, zone, info):
        members = sorted(set().union(*(self.zones.get(z, set()) for z in info["zones"])))
        bosses = [c for c in (self.candidate(ident, info["zones"]) for ident in members) if c]
        bosses.sort(key=lambda c: (c["confidence"] != "strong", c["npc"]))
        return {"zone": zone, "instance": info["instance"], "name": info["name"], "entrances": info["entrances"],
                "npcs": len(members), "bosses": bosses}


def calibrate(exporter, dungeons):
    sys.path.insert(0, HERE)
    import dungeon_data
    rows, total = [], [0, 0, 0, 0, 0]
    for key, reviewed in dungeon_data.BOSSES.items():
        zone = dungeon_data.ZONES[key]
        found = exporter.dungeon(zone, dungeons[zone])["bosses"]
        strong, every = {b["npc"] for b in found if b["confidence"] == "strong"}, {b["npc"] for b in found}
        known = set(reviewed)
        row = [len(known), len(strong & known), len(strong), len(every & known), len(every)]
        rows.append([key] + row)
        total = [a + b for a, b in zip(total, row)]
    print(f"{'dungeon':17}{'reviewed':>9}{'strong':>14}{'strong+weak':>14}   (reviewed bosses found / exported)")
    for key, known, hit, count, hit_all, count_all in rows + [["TOTAL"] + total]:
        print(f"{key:17}{known:>9}{f'{hit}/{count}':>14}{f'{hit_all}/{count_all}':>14}")


def report(export):
    source = export["source"]
    lines = ["# Forever dungeon bosses: candidates from QuestieDB (generated by tools/questie_bosses.py)", "",
             f"Source: QuestieDB {source['version']}, build {source['commit']}. Review material, not for shipping: see "
             "LICENSE in the tool.", "",
             "Bosses are inferred from loot, not marked in the source. Rows are not in fighting order. "
             f"Missing in the source: {', '.join(export['missing'])}."]
    for d in export["dungeons"]:
        lines += ["", f"## {d['name']} (zone {d['zone']}, instance {d['instance'] or 'unknown'})", "",
                  f"{d['npcs']} NPCs known."]
        if not d["bosses"]:
            lines += ["", "No candidates."]
            continue
        lines += ["", "| NPC | enUS | deDE | confidence | evidence | level | class | signature loot |",
                  "|---|---|---|---|---|---|---|---|"]
        for b in d["bosses"]:
            levels = "?" if not b["hi"] else str(b["hi"]) if b["lo"] == b["hi"] else f"{b['lo'] or '?'}-{b['hi']}"
            loot = ", ".join(f"{p['name']} ({p['itemLevel'] or '?'})" for p in b["loot"])
            lines.append(f"| {b['npc']} | {b['n']['enUS']} | {b['n']['deDE'] or ''} | {b['confidence']} | "
                         f"{', '.join(b['evidence'])} | {levels} | {b['cls']} | {loot} |")
    return "\n".join(lines) + "\n"


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("questiedb", help="the addon folder: .../Interface/AddOns/QuestieDB")
    parser.add_argument("--out", default=os.path.join(HERE, "out"), help="output folder (default: tools/out)")
    parser.add_argument("--zone", type=int, action="append", help="only this zone id (repeatable; Classic ids work)")
    parser.add_argument("--calibrate", action="store_true", help="only measure the rule on the Classic dungeons")
    args = parser.parse_args()
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    try:
        check_schema(args.questiedb)
        dungeons = read_dungeons(args.questiedb)
        database = Database(args.questiedb)
        exporter = Exporter(database)
        if args.calibrate:
            calibrate(exporter, dungeons)
            return 0
        wanted = args.zone or sorted(z for z in dungeons if z >= FIRST_FOREVER_ZONE)
        unknown = [z for z in wanted if z not in dungeons]
        if unknown:
            raise ExportError(f"not a dungeon zone in QuestieDB: {', '.join(map(str, unknown))}")
        export = {"source": {"addon": "QuestieDB", "version": database.meta.get("Version"),
                             "commit": database.meta.get("X-BUILD-COMMIT"), "tocSha256": database.sha256},
                  "rule": {"shared": SHARED, "strongItems": STRONG_ITEMS},
                  "missing": ["fighting order", "creature type (ty)", "model (disp)", "abilities",
                              "most levels and German names"],
                  "dungeons": [exporter.dungeon(z, dungeons[z]) for z in sorted(set(wanted))]}
    except ExportError as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    os.makedirs(args.out, exist_ok=True)
    write(os.path.join(args.out, "questie-bosses.json"), json.dumps(export, ensure_ascii=False, indent=1) + "\n")
    write(os.path.join(args.out, "questie-bosses.md"), report(export))
    for d in export["dungeons"]:
        strong = sum(b["confidence"] == "strong" for b in d["bosses"])
        print(f"{d['zone']:>6}  {d['name']:28} {d['npcs']:>4} NPCs  {strong:>3} strong  "
              f"{len(d['bosses']) - strong:>3} weak")
    return 0


if __name__ == "__main__":
    sys.exit(main())
