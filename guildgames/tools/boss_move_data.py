"""Writes Core/Data/BossMoveData.lua: one boss move per shipped dungeon boss (Core/Data/DungeonData.lua).

Each boss gets a move kind (one of the boss move templates in Core/Minigames/DuelAbilities.lua) and an element. The kind
comes from the boss's original ability on the wiki, mapped onto the effect vocabulary by tools/boss_moves.py
(features/118-.../evidence/selection.json); a boss without one gets a kind by its creature type, OVERRIDES corrects misread ones. SIGNATURES get a move of their
own (kind "signature", DuelBossMoves.SIGNATURES). Every other move's name is the
boss's short name plus the kind's noun (built in the addon), so no wiki text is shipped.

Usage (from guildgames/): python -I tools/boss_move_data.py [--check]
--check: exit 1 when the data file is not what this tool would write.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DUNGEON_DATA = ROOT / "Core" / "Data" / "DungeonData.lua"
SELECTION = ROOT / "features" / "118-ability-books-from-dungeon-boss-abilities" / "evidence" / "selection.json"
OUT = ROOT / "Core" / "Data" / "BossMoveData.lua"

# the first mapped effect of the wiki ability -> the boss move kind
KIND_BY_EFFECT = {
    "lifesteal": "drain", "dot": "blight", "stun": "hammer", "sleep": "slumber", "silence": "hush",
    "heal": "renewal", "hot": "renewal", "cleanse": "renewal", "multiHit": "flurry", "execute": "doom",
    "shield": "bulwark", "guard": "bulwark", "counter": "bulwark", "field": "dominion", "teamHeal": "rally",
    "recoil": "fury", "selfDamage": "fury", "sacrifice": "fury", "forceSwitch": "terror", "taunt": "terror",
    "dispel": "sunder", "pierce": "smash", "charge": "smash",
}
PLAIN_HIT = ["smash", "sunder", "fury"]
# a boss without a mapped ability: kinds by creature type id, taken in turn
KINDS_BY_TYPE = {
    1: ["flurry", "blight", "fury"], 2: ["fury", "blight", "dominion"], 3: ["drain", "curse", "terror"],
    4: ["dominion", "smash", "blight"], 5: ["smash", "hammer"], 6: ["blight", "drain", "curse"],
    7: ["hammer", "flurry", "curse", "warcry", "doom", "rally"], 9: ["hammer", "bulwark"], 10: ["blight", "terror"],
}
ELEMENT_BY_TYPE = {1: "physical", 2: "fire", 3: "shadow", 4: "fire", 5: "physical", 6: "shadow", 7: "physical",
                   9: "storm", 10: "nature"}
TITLES = {"lord", "lady", "baron", "baroness", "archmage", "ambassador", "emperor", "high", "overlord", "general",
          "commander", "king", "prince", "princess", "captain", "mr.", "magister", "doctor", "instructor", "warchief",
          "highlord", "matriarch", "erzmagier", "botschafter", "imperator", "hochlord", "kommandant", "könig", "prinz",
          "prinzessin", "kapitän", "hauptmann", "doktor", "magistrix", "obergeneral", "kriegshäuptling", "hochlady",
          "baronin", "fürst", "fürstin", "lehrerin", "lehrer"}
# reviewed short names where the rule picks a poor word (npc id -> enUS, deDE)
SHORT_NAMES = {
    639: ("VanCleef", "van Cleef"), 5709: ("Eranikus", "Eranikus"), 6229: ("Pummeler", "Verprügler"),
    6235: ("Electrocutioner", "Elektrokutor"), 7206: ("Stone Keeper", "Steinbewahrer"), 7291: ("Galgann", "Galgann"),
    7357: ("Mordresh", "Mordresh"), 7796: ("Nekrum", "Nekrum"), 9537: ("Hurley", "Hurley"), 10264: ("Solakar", "Solakar"),
    10516: ("The Unforgiven", "Der Unverziehene"), 10584: ("Urok", "Urok"), 11490: ("Zevrim", "Zevrim"),
}
# bosses with a hand-made move of their own (DuelBossMoves.SIGNATURES)
SIGNATURES = {
    11520, 3654, 639, 4275, 4829, 7800, 4421, 3975, 3977, 7358, 2748, 7273, 12201, 5709, 9019, 10363, 11501,
    1853, 10440, 10813,
    11517, 3886, 4278, 4830, 4832, 4543, 3976, 8567, 7354, 6910, 7795, 7275, 13596, 5720, 9319, 9027, 9041, 9196,
    9237, 10268, 10430, 11488, 11261, 10507, 10811, 10435, 10439,
}
# hand-picked (kind, element) where the keyword mapping misreads the boss's ability (npc id)
OVERRIDES = {
    11518: ("curse", "shadow"),      # Jergosh: Curse of Weakness
    3670: ("fury", "storm"),         # Pythas: Lightning Bolt
    646: ("hammer", "physical"),     # Mr. Smite: his stomp stuns
    3887: ("curse", "shadow"),       # Silverlaine: Veil of Shadow weakens
    3927: ("flurry", "physical"),    # Nandos: calls his wolves
    12876: ("dominion", "frost"),    # Aquanis: a water elemental
    4424: ("renewal", "nature"),     # Thorncurse: Chain Heal
    4542: ("bulwark", "holy"),       # Fairbanks: Power Word: Shield
    13282: ("flurry", "nature"),     # Noxxion: splits into spawn
    12258: ("blight", "physical"),   # Razorlash: Puncture bleeds
    5721: ("terror", "physical"),    # Dreamscythe: Wing Flap throws back
    5719: ("terror", "physical"),    # Morphaz: Wing Flap
    5722: ("terror", "physical"),    # Hazzas: Wing Flap
    5710: ("curse", "shadow"),       # Jammal'an: Curse of Weakness
    9033: ("rally", "physical"),     # Angerforge: calls reinforcements
    9236: ("curse", "shadow"),       # Vosh'gajin: Curse of Blood
    9568: ("flurry", "physical"),    # Wyrmthalak: cleaves, calls his guards
    13280: ("flurry", "frost"),      # Hydrospawn: splits into Hydrolings
    14327: ("curse", "shadow"),      # Lethtendris: Curse of Thorns
    11487: ("bulwark", "shadow"),    # Kalendris: Shadowform
    11496: ("curse", "shadow"),      # Immol'thar: the slowing gaze
    14325: ("bulwark", "physical"),  # Kromcrush: Retaliation
    10808: ("warcry", "physical"),   # Timmy: Enrage
    10436: ("terror", "shadow"),     # Anastari: Possess
}
SUFFIX = re.compile(r"\s+(the|der|die|das)\s+.*$", re.IGNORECASE)


def short_name(name):
    """The boss's name without a title or "the ..." part; a long rest becomes its last word."""
    name = SUFFIX.sub("", name.strip())
    words = name.split()
    while len(words) > 1 and words[0].lower() in TITLES:
        words = words[1:]
    rest = " ".join(words)
    if len(rest) > 14 and len(words) > 1:
        rest = words[-1]
    return rest


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def shipped_bosses():
    text = DUNGEON_DATA.read_text(encoding="utf-8")
    creatures = {}
    for match in re.finditer(r"\{ npc = (\d+), [^\n]*?ty = (\d+),[^\n]*?n = \{ deDE = (\"(?:[^\"\\]|\\.)*\"), enUS = (\"(?:[^\"\\]|\\.)*\") \}", text):
        creatures[int(match.group(1))] = {"ty": int(match.group(2)), "deDE": json.loads(match.group(3)), "enUS": json.loads(match.group(4))}
    bosses = []
    for match in re.finditer(r"\{ key = \"(\w+)\",[^\n]*\n\s*bosses = \{ ([\d, ]+) \}", text):
        for index, npc in enumerate(int(value) for value in match.group(2).split(",")):
            bosses.append({"dungeon": match.group(1), "index": index + 1, "npc": npc, **creatures[npc]})
    return bosses


def main(argv):
    selection = {entry["npc"]: entry for entry in json.loads(SELECTION.read_text(encoding="utf-8"))}
    lines, counts, turn = [], {}, {}
    for boss in shipped_bosses():
        proposal = selection.get(boss["npc"]) or {}
        effects = proposal.get("effects")
        if effects:
            first = effects[0]["type"]
            kind = KIND_BY_EFFECT.get(first)
            if first == "stage":
                kind = "warcry" if effects[0].get("who") == "self" else "curse"
        elif effects is not None:   # an ability that is only a hit
            kind = PLAIN_HIT[boss["npc"] % len(PLAIN_HIT)]
        else:
            kind = None
        if not kind:
            options = KINDS_BY_TYPE.get(boss["ty"], ["smash"])
            turn[boss["ty"]] = turn.get(boss["ty"], -1) + 1
            kind = options[turn[boss["ty"]] % len(options)]
        if boss["npc"] in SIGNATURES:
            kind = "signature"
        element = proposal.get("element") or ELEMENT_BY_TYPE.get(boss["ty"], "physical")
        if boss["npc"] in OVERRIDES:
            kind, element = OVERRIDES[boss["npc"]]
        counts[kind] = counts.get(kind, 0) + 1
        lines.append("        {{ npc = {npc}, dungeon = {dungeon}, ty = {ty}, kind = {kind}{element}, s = {{ deDE = {de}, enUS = {en} }} }},".format(
            npc=boss["npc"], ty=boss["ty"], dungeon=lua_string(boss["dungeon"]), kind=lua_string(kind), element="" if kind == "signature" else ", element = " + lua_string(element),
            de=lua_string(SHORT_NAMES[boss["npc"]][1] if boss["npc"] in SHORT_NAMES else short_name(boss["deDE"])),
            en=lua_string(SHORT_NAMES[boss["npc"]][0] if boss["npc"] in SHORT_NAMES else short_name(boss["enUS"]))))
    body = "\n".join([
        "local addonName, addon = ...",
        "",
        "-- One boss move per shipped dungeon boss: generated by tools/boss_move_data.py from Core/Data/DungeonData.lua and",
        "-- the reviewed boss ability mapping (tools/boss_move_data.py names it). Do not edit by hand. kind: a boss move template of",
        "-- Core/Minigames/DuelAbilities.lua; ty: the boss's creature type id (the move is bound to it); element: the move's",
        "-- element (a \"signature\" brings its own, DuelBossMoves.SIGNATURES); s: the boss's short name per client",
        "-- language (the move is called after it).",
        "addon.BossMoveData = {",
        "    MOVES = {",
        *lines,
        "    },",
        "}",
        "",
    ])
    if "--check" in argv:
        current = OUT.read_text(encoding="utf-8") if OUT.exists() else ""
        if current != body:
            print("Core/Data/BossMoveData.lua is stale: run python -I tools/boss_move_data.py")
            return 1
        print("Core/Data/BossMoveData.lua is current")
        return 0
    OUT.write_text(body, encoding="utf-8", newline="\n")
    print(f"{len(lines)} boss moves; kinds: " + ", ".join(f"{kind} {count}" for kind, count in sorted(counts.items())))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
