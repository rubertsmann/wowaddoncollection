"""Look up quests, NPCs, items and objects in an installed QuestieDB addon, with ids resolved to names.

Dev tool. Reuses the decoder of guildgames/tools/questie_bosses.py. Reads only; prints to the terminal.

Usage: python -I query.py <npc|item|quest|object> <id | name pattern> [--zone <zone id>] [--limit <n>] [--json]
                          [--questiedb <addon folder>]
One match prints the full record, more print one line each. An NPC also lists the items it drops and the quests that
want it killed. --zone keeps NPCs and objects that spawn in the zone (pattern "." lists all) and quests filed under it.
"""
import argparse
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), *[".."] * 4))
sys.path.insert(0, os.path.join(ROOT, "guildgames", "tools"))
import questie_bosses as qdb  # noqa: E402

DEFAULT = r"C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\QuestieDB"
KINDS = {"npc": "Npc", "item": "Item", "quest": "Quest", "object": "Object"}
# fields that hold a plain list of ids -> the kind the ids belong to
REFERENCES = {
    "npcDrops": "Npc", "vendors": "Npc", "objectDrops": "Object", "itemDrops": "Item", "questRewards": "Quest",
    "relatedQuests": "Quest", "questStarts": "Quest", "questEnds": "Quest", "preQuestGroup": "Quest",
    "preQuestSingle": "Quest", "childQuests": "Quest", "inGroupWith": "Quest", "exclusiveTo": "Quest",
    "breadcrumbs": "Quest", "requiredSourceItems": "Item",
}
SINGLE = {"startQuest": "Quest", "sourceItemId": "Item", "nextQuestInChain": "Quest", "parentQuest": "Quest",
          "breadcrumbForQuestId": "Quest"}
GROUPS = {"startedBy": ("Npc", "Object", "Item"), "finishedBy": ("Npc", "Object")}
OBJECTIVES = {1: "Npc", 2: "Object", 3: "Item"}


class Lookup:
    def __init__(self, folder):
        self.database = qdb.Database(folder)
        self.known = {kind: set(ids) for kind, ids in self.database.ids.items()}
        self.fields = {}
        for low, kind in KINDS.items():
            text = qdb.read_text(folder, "src", "meta", f"{low}Meta.lua")
            keys = re.search(r"keys = \{(.*?)\n  \}", text, re.S)
            if not keys:
                raise qdb.ExportError(f"{low}Meta.lua: no key list; its format has changed")
            self.fields[kind] = {int(n): name for name, n in re.findall(r"\['(\w+)'\] = (\d+),", keys.group(1))}

    def named(self, kind, ident):
        row = self.database.record(kind, ident)
        return {self.fields[kind].get(number, str(number)): value for number, value in sorted(row.items())}

    def label(self, kind, ident):
        name = self.named(kind, ident).get("name") if ident in self.known[kind] else None
        return f"{ident} {name or '(unknown)'}"

    def labels(self, kind, idents):
        return [self.label(kind, ident) for ident in qdb.as_map(idents).values()]

    def full(self, kind, ident):
        result = {"id": ident}
        for field, value in self.named(kind, ident).items():
            if field in REFERENCES:
                value = self.labels(REFERENCES[field], value)
            elif field in SINGLE and value:
                value = self.label(SINGLE[field], value)
            elif field in GROUPS:
                groups = qdb.as_map(value)
                value = {k: self.labels(k, groups[i]) for i, k in enumerate(GROUPS[field], 1) if i in groups}
            elif field == "objectives":
                groups = qdb.as_map(value)
                value = {OBJECTIVES.get(i, f"group {i}"):
                         [self.label(OBJECTIVES[i], qdb.as_map(t).get(1)) for t in qdb.as_map(group).values()]
                         if i in OBJECTIVES else group for i, group in groups.items()}
            elif field == "waypoints":
                value = "(paths left out)"
            result[field] = value
        if kind == "Npc":
            result["drops (from items)"] = [
                f"{item} {row.get('name')} (item level {row.get('itemLevel')})" for item, row in self.every("Item")
                if ident in (row.get("npcDrops") or [])]
            result["kill objective of"] = [
                f"{quest} {row.get('name')}" for quest, row in self.every("Quest")
                if any(qdb.as_map(t).get(1) == ident
                       for t in qdb.as_map(qdb.as_map(row.get("objectives")).get(1)).values())]
        return result

    def every(self, kind):
        return ((ident, self.named(kind, ident)) for ident in self.database.ids[kind])


def in_zone(row, zone):
    return zone in (row.get("zoneID"), row.get("zoneOrSort")) or zone in qdb.as_map(row.get("spawns"))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("kind", choices=KINDS)
    parser.add_argument("what", help="an id, or a regular expression for the English name")
    parser.add_argument("--zone", type=int)
    parser.add_argument("--limit", type=int, default=50)
    parser.add_argument("--json", action="store_true", help="full records as JSON, for every match up to --limit")
    parser.add_argument("--questiedb", default=DEFAULT)
    args = parser.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")
    kind = KINDS[args.kind]
    if args.zone and kind == "Item":
        parser.error("items have no zone: list the zone's NPCs, then look at their drops")
    try:
        lookup = Lookup(args.questiedb)
        if args.what.isdigit():
            matches = [int(args.what)] if int(args.what) in lookup.known[kind] else []
        else:
            pattern = re.compile(args.what, re.I)
            matches = [i for i, row in lookup.every(kind) if pattern.search(row.get("name") or "")
                       and (not args.zone or in_zone(row, args.zone))]
        print(f"QuestieDB {lookup.database.meta.get('Version')}: {len(matches)} match(es)", file=sys.stderr)
        shown = matches[:args.limit]
        if args.json:
            print(json.dumps([lookup.full(kind, i) for i in shown], ensure_ascii=False, indent=1))
        elif len(matches) == 1:
            for field, value in lookup.full(kind, matches[0]).items():
                print(f"{field}: {value if isinstance(value, str) else json.dumps(value, ensure_ascii=False)}")
        else:
            for ident in shown:
                print(lookup.label(kind, ident))
            if len(matches) > len(shown):
                print(f"... {len(matches) - len(shown)} more (--limit)")
    except (qdb.ExportError, re.error) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0 if matches else 3


if __name__ == "__main__":
    sys.exit(main())
