"""Propose one companion duel move per Classic dungeon boss from the boss abilities in the encounter database.

Dev tool, not shipped. Reads the SQLite file of tools/encounter_db.py and writes a review table (markdown) and the
same proposals as JSON. Nothing here goes into the addon directly: each proposal is a starting point that is
reviewed, renamed and balanced before it becomes a DuelAbilities entry (guildgames-new-move skill).

Per boss:
  - the abilities of its original version only: sections or pages of later expansions are left out;
  - each ability is mapped by keywords of its name and description onto the duel effect vocabulary
    (DuelAbilities.EFFECTS) and an element; the ability with the most telling mapping is proposed;
  - learners = the boss's creature type; rarity legendary (a boss book is a legendary book: dropped by its boss and
    offered in the daily shop's legendary slot); `last` marks the dungeon's last boss (a candidate for more power);
  - flavor: where the move comes from ("Learned from <boss> in <dungeon>."); the addon builds it from one EN/DE
    template and the shipped names, so this column only shows the English result.

Usage: python -I tools/boss_moves.py <encounters.sqlite> <out.md> [--json <out.json>] [--raids]
"""
import json
import re
import sqlite3
import sys

# Classic 5-player dungeons by InstanceID (the id GetInstanceInfo gives); raids only with --raids
DUNGEONS = {389: "ragefire", 36: "deadmines", 43: "wailing", 33: "shadowfang", 48: "blackfathom", 34: "stockade",
            90: "gnomeregan", 47: "razorfenkraul", 189: "scarlet", 129: "razorfendowns", 70: "uldaman",
            209: "zulfarrak", 349: "maraudon", 109: "sunkentemple", 230: "blackrockdepths", 229: "blackrockspire",
            429: "diremaul", 289: "scholomance", 329: "stratholme"}
RAIDS = {409: "moltencore", 249: "onyxia", 469: "blackwing", 309: "zulgurub", 509: "aq20", 531: "aq40",
         533: "naxxramas"}

# headings and pages of later versions of a boss
LATER = re.compile(r"cataclysm|mists|pandaria|warlords|legion|battle for azeroth|shadowlands|dragonflight|"
                   r"the war within|heroic|mythic|timewalking|adventure guide|dungeon journal|firelands|"
                   r"burning crusade|wrath|in hearthstone|hearthstone|rpg|patch changes|season", re.I)

CREATURE_TYPES = {"beast", "dragonkin", "demon", "elemental", "giant", "undead", "humanoid", "critter",
                  "mechanical", "aberration"}

ELEMENTS = [  # first match wins
    ("fire", r"fire|flame|burn|lava|magma|immolat|scorch|inferno|blaze|ember|molten"),
    ("frost", r"frost|ice\b|icy|cold|freez|chill|blizzard|snow"),
    ("storm", r"lightning|thunder|storm|shock|static|electric|chain"),
    ("shadow", r"shadow|curse|void|dark|fear|terrif|horror|drain|soul|death|necro|banish"),
    ("nature", r"poison|venom|acid|nature|disease|plague|toxic|sting|web|root|thorn|spore|slime|ooze|slumber|vine|"
               r"druid|nightmare|entangl|saliva"),
    ("arcane", r"arcane|mana|blink|polymorph|teleport|magic"),
    ("holy", r"holy|light\b|smite|divine|consecrat|seal|bless|justice"),
]

# keyword rules -> one effect each (fields as in DuelAbilities.EFFECTS); score = how telling the match is
RULES = [
    (r"stun|knock(s|ed)? down|bash|stomp|concuss|daze|war stomp", 5,
     {"type": "stun", "chance": 30}),
    (r"sleep|charm|polymorph|sheep|fear|terrif|horror|mind control|dominat|hypno", 5,
     {"type": "sleep", "chance": 30}),
    (r"silence|interrupt|counterspell|pummel|kick", 5, {"type": "silence", "chance": 50}),
    (r"drain life|leech|siphon|life steal|lifesteal|vampir|drain", 4, {"type": "lifesteal", "pct": 50}),
    (r"poison|venom|toxin", 4, {"type": "dot", "kind": "poison", "chance": 60, "turns": 3, "pct": 6}),
    (r"rend|bleed|wound|gash|maim|lacerat", 4, {"type": "dot", "kind": "bleed", "chance": 60, "turns": 3, "pct": 6}),
    (r"disease|plague|decay|rot|curse of|wither", 4,
     {"type": "dot", "kind": "decay", "chance": 60, "turns": 3, "pct": 6}),
    (r"immolat|burning|ignite|combustion|set ablaze|fire damage every", 4,
     {"type": "dot", "kind": "burn", "chance": 60, "turns": 3, "pct": 6}),
    (r"renew|rejuvenat|regrowth|over time.*heal|heals? .* every", 4, {"type": "hot", "turns": 3, "pct": 8}),
    (r"\bheal|mend|restor", 4, {"type": "heal", "pct": 25}),
    (r"sunder|armor|expose|reduc\w* .*defen|weaken", 3, {"type": "stage", "who": "target", "stat": "def", "stages": -1}),
    (r"demoraliz|reduc\w* .*attack power|cripple|curse of weakness", 3,
     {"type": "stage", "who": "target", "stat": "atk", "stages": -1}),
    (r"enrage|frenzy|berserk|attack speed|bloodlust|battle shout|empower|rage", 3,
     {"type": "stage", "who": "self", "stat": "atk", "stages": 2}),
    (r"shield|absorb|barrier|ward|stoneskin|harden", 3, {"type": "shield", "pct": 20}),
    (r"reflect|retaliat|thorns|spike", 3, {"type": "counter"}),
    (r"cleave|whirlwind|sweep|thrash|flurry|multi|volley|barrage|summon|calls? (forth|for)", 2,
     {"type": "multiHit", "minimum": 2, "maximum": 3}),
    (r"knock(s|ed)? (back|away)|wing buffet|fling|hurl", 2, {"type": "forceSwitch", "chance": 30}),
    (r"execute|below 20|low health|finish", 2, {"type": "execute", "below": 25, "bonus": 50}),
    (r"taunt|challeng", 2, {"type": "taunt"}),
    (r"cleanse|dispel|purge", 2, {"type": "dispel"}),
]


def element_of(text):
    for element, pattern in ELEMENTS:
        if re.search(r"\b(?:" + pattern + ")", text, re.I):
            return element
    return "physical"


def mapping(name, description):
    text = f"{name or ''} {description or ''}"
    effects, score = [], 0
    for pattern, weight, effect in RULES:
        if re.search(r"\b(?:" + pattern + ")", text, re.I) and all(e["type"] != effect["type"] for e in effects):
            effects.append(dict(effect))
            score += weight
        if len(effects) == 2:
            break
    if description:
        score += 1
    return effects, score, element_of(text)


def camel(name):
    words = re.findall(r"[A-Za-z0-9]+", (name or "").replace("'", ""))
    return (words[0].lower() + "".join(w.capitalize() for w in words[1:])) if words else "move"


def main(argv):
    if len(argv) < 3:
        print(__doc__, file=sys.stderr)
        return 2
    database, out = argv[1], argv[2]
    json_out = argv[argv.index("--json") + 1] if "--json" in argv else None
    wanted = dict(DUNGEONS, **(RAIDS if "--raids" in argv else {}))
    connection = sqlite3.connect(database)
    connection.row_factory = sqlite3.Row
    rows = connection.execute("""
        SELECT e.instance, e.encounter, e.section, e.original, e.page, e.map, b.resolved, b.source_page, b.npc,
               b.creature, b.rank, b.level_low, b.level_high
        FROM encounters e LEFT JOIN bosses b ON b.page = e.page
        WHERE e.instance IN (%s) ORDER BY e.instance, e.original DESC, e.encounter""" % ",".join("?" * len(wanted)),
        list(wanted)).fetchall()
    # one row per boss page; the original row (no patch value) wins, else the Classic table's
    bosses, seen = [], set()
    for row in rows:
        if row["page"] in seen:
            continue
        if not row["original"] and row["section"] != "classic":
            continue
        seen.add(row["page"])
        bosses.append(row)
    last = {}
    for boss in bosses:
        last[boss["instance"]] = boss["page"]

    proposals, used = [], set()
    for boss in bosses:
        abilities = connection.execute(
            "SELECT name, description, section, source_page FROM abilities WHERE boss_page = ?", (boss["page"],)).fetchall()
        original = [a for a in abilities if not LATER.search(a["section"] or "") and not LATER.search(a["source_page"] or "")]
        best = None
        for ability in original:
            effects, score, element = mapping(ability["name"], ability["description"])
            if camel(ability["name"]) in used:
                score -= 4   # another boss already teaches this one: prefer a move of its own
            if best is None or score > best[0]:
                best = (score, ability, effects, element)
        creature = (boss["creature"] or "").lower()
        entry = {"dungeon": wanted[boss["instance"]], "instance": boss["instance"], "boss": boss["resolved"] or boss["page"],
                 "npc": boss["npc"], "creature": creature if creature in CREATURE_TYPES else None,
                 "level": boss["level_high"], "rank": boss["rank"],
                 "rarity": "legendary", "last": last[boss["instance"]] == boss["page"], "map": boss["map"],
                 "flavor": "Learned from {} in {}.".format(boss["resolved"] or boss["page"], boss["map"]),
                 "abilities_total": len(abilities), "abilities_original": len(original)}
        if best:
            score, ability, effects, element = best
            move = camel(ability["name"])
            if move in used:
                move = move + camel(boss["resolved"] or boss["page"]).capitalize()
            used.add(move)
            entry.update({"ability": ability["name"], "description": ability["description"],
                          "section": ability["section"], "source_page": ability["source_page"], "id": move,
                          "element": element, "effects": effects, "score": score})
        proposals.append(entry)

    with open(out, "w", encoding="utf-8") as handle:
        handle.write("# Boss move proposals (generated by tools/boss_moves.py, review before use)\n\n")
        handle.write("One legendary move per Classic dungeon boss. Effects use the existing vocabulary only; "
                     "numbers are first guesses for the balance pass. `-` = no original ability on the wiki: needs a hand pick.\n\n")
        handle.write("| Dungeon | Boss | npc | Type | Lvl | Last | Wiki ability | Move id | Element | Effects | Flavor |\n")
        handle.write("|---|---|---|---|---|---|---|---|---|---|---|\n")
        for p in proposals:
            effects = "; ".join(" ".join(f"{k}={v}" for k, v in e.items()) for e in p.get("effects", [])) or "hit only"
            handle.write("| {} | {} | {} | {} | {} | {} | {} | {} | {} | {} | {} |\n".format(
                p["dungeon"], p["boss"], p["npc"] or "-", p["creature"] or "-", p["level"] or "-", "yes" if p["last"] else "",
                p.get("ability") or "-", p.get("id") or "-", p.get("element") or "-",
                effects if p.get("ability") else "-", p["flavor"]))
    if json_out:
        with open(json_out, "w", encoding="utf-8") as handle:
            json.dump(proposals, handle, ensure_ascii=False, indent=1)
    with_move = sum(1 for p in proposals if p.get("ability"))
    print(f"{len(proposals)} bosses, {with_move} with a proposed move, {len(proposals) - with_move} need a hand pick",
          file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
