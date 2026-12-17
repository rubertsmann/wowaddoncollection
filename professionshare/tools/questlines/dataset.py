"""Turning parsed guides and quest pages into the addon's Core/Data/QuestLineDataset.lua, plus the checks behind it.

Pure functions: the inputs are the out/<key>.guide.json and out/<key>.quests.json shapes, the output is Lua text. The
guide's part/step order is the chain order; the quest pages' "requires" only check it (a quest that needs one of the
line's quests from the same or a later step is reported, never silently reordered).
"""

from __future__ import annotations

import guide

VERSION = 1
SOURCE_KINDS = ("c", "v", "d", "o", "q")


def _step_positions(parsed_guide: dict) -> dict[int, tuple[int, int]]:
    positions: dict[int, tuple[int, int]] = {}
    for part in parsed_guide["parts"]:
        for step in part["steps"]:
            for entry in step["quests"]:
                positions.setdefault(entry["id"], (part["n"], step["n"]))
    return positions


def chain_problems(parsed_guide: dict, quests: dict[int, dict]) -> list[str]:
    """A quest whose page requires another quest of the line that the guide puts in the same or a later step."""
    positions = _step_positions(parsed_guide)
    problems = []
    for quest_id, position in positions.items():
        page = quests.get(quest_id)
        for required in (page or {}).get("requires") or []:
            if required in positions and positions[required] >= position:
                problems.append(f"quest {quest_id} (step {position[0]}.{position[1]}) requires quest {required} "
                                f"(step {positions[required][0]}.{positions[required][1]}): guide order is wrong")
    return problems


def location_problems(parsed_guide: dict, quests: dict[int, dict]) -> list[str]:
    """Quests the addon cannot place at all: no page, or no zone on the giver, the ender or the quest itself.

    A quest without a giver (Wowhead names no start: it is offered automatically) is placed by its ender; a giver or
    ender without a map spot (a ghost, an NPC inside an instance) falls back to the quest's zone, without coords.
    """
    problems = []
    for quest_id in guide.quest_ids(parsed_guide):
        page = quests.get(quest_id)
        if page is None:
            problems.append(f"quest {quest_id}: no quest page data")
            continue
        places = [place for place in (page["giver"], page.get("ender")) if place]
        if page.get("zone") or any("zone" in place or "item" in place for place in places):
            continue
        problems.append(f"quest {quest_id}: no zone for its giver, its ender or the quest")
    return problems


def reward_set_problems(parsed_guide: dict, quests: dict[int, dict]) -> list[str]:
    """A class quest whose page rewards a piece of another class's set: the guide linked the wrong quest."""
    owner = {item: token for token, items in (parsed_guide.get("sets") or {}).items() for item in items}
    problems = []
    for part in parsed_guide["parts"]:
        for step in part["steps"]:
            for entry in step["quests"]:
                page = quests.get(entry["id"])
                if not page or not entry.get("class"):
                    continue
                others = sorted({owner[item] for item in page["reward"] + page["choice"]
                                 if item in owner and owner[item] != entry["class"]})
                if others:
                    problems.append(f"part {part['n']} step {step['n']}: quest {entry['id']} is linked for "
                                    f"{entry['class']}/{entry.get('side', '-')} but rewards {', '.join(others)} "
                                    "set items (add a correction to sources.json)")
    return problems


def outside_requires(parsed_guide: dict, quests: dict[int, dict]) -> list[str]:
    """Prerequisites that are not part of the line (worth a look: the line may need an extra quest)."""
    positions = _step_positions(parsed_guide)
    notes = []
    for quest_id in positions:
        for required in (quests.get(quest_id) or {}).get("requires") or []:
            if required not in positions:
                notes.append(f"quest {quest_id} requires quest {required}, which is not in the line")
    return notes


def class_view(parsed_guide: dict, quests: dict[int, dict], class_token: str, side: str) -> list[dict]:
    """The steps one character does with the items each needs, in order (used to check a line by hand)."""
    view = []
    for step in guide.for_class(parsed_guide, class_token, side):
        needs = []
        for quest_id in step["quests"]:
            needs += [(need["item"], need["qty"]) for need in (quests.get(quest_id) or {}).get("need", [])]
        view.append({"part": step["part"], "n": step["n"], "quests": step["quests"], "need": needs})
    return view


# ---------------------------------------------------------------------------------------------------------- Lua out

def _lua_place(place: dict | None) -> str:
    if not place:
        return "nil"
    fields = []
    for key in ("npc", "object", "item", "zone", "x", "y"):
        if key in place:
            fields.append(f"{key} = {place[key]}")
    return "{ " + ", ".join(fields) + " }"


def _lua_ids(ids: list[int]) -> str:
    return "{ " + ", ".join(str(i) for i in ids) + " }" if ids else "{}"


def _lua_string(text: str) -> str:
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'


def _lua_title(title) -> str:
    """The line's title by client language ({"enUS": ..., "deDE": ...}), the only display text in the file."""
    if not isinstance(title, dict) or not isinstance(title.get("enUS"), str):
        raise ValueError("a line needs a title with at least enUS")
    parts = [f"{locale} = {_lua_string(title[locale])}" for locale in sorted(title)
             if isinstance(locale, str) and locale.isalpha() and isinstance(title[locale], str)]
    return "{ " + ", ".join(parts) + " }"


def _lua_line(parsed_guide: dict) -> list[str]:
    out = [f'        {{ key = "{parsed_guide["key"]}", title = {_lua_title(parsed_guide.get("title"))}, parts = {{']
    for part in parsed_guide["parts"]:
        out.append("            { steps = {")
        for step in part["steps"]:
            entries = []
            for entry in step["quests"]:
                fields = [f"id = {entry['id']}"]
                if entry.get("side"):
                    fields.append(f'side = "{entry["side"]}"')
                if entry.get("class"):
                    fields.append(f'class = "{entry["class"]}"')
                entries.append("{ " + ", ".join(fields) + " }")
            out.append("                { quests = { " + ", ".join(entries) + " } },")
        out.append("            } },")
    out.append("        }, sets = {")
    for class_token in sorted(parsed_guide.get("sets") or {}):
        out.append(f"            {class_token} = {_lua_ids(parsed_guide['sets'][class_token])},")
    out.append("        } },")
    return out


def _lua_quest(quest_id: int, page: dict) -> str:
    fields = []
    if page.get("side"):
        fields.append(f'side = "{page["side"]}"')
    if page.get("zone"):
        fields.append(f"zone = {page['zone']}")
    if page.get("giver"):
        fields.append(f"giver = {_lua_place(page['giver'])}")
    if page.get("ender"):
        fields.append(f"ender = {_lua_place(page['ender'])}")
    if page.get("need"):
        fields.append("need = { " + ", ".join(f"{{ {n['item']}, {n['qty']} }}" for n in page["need"]) + " }")
    if page.get("money"):
        fields.append(f"money = {page['money']}")
    if page.get("reward"):
        fields.append(f"reward = {_lua_ids(page['reward'])}")
    if page.get("choice"):
        fields.append(f"choice = {_lua_ids(page['choice'])}")
    return f"        [{quest_id}] = {{ " + ", ".join(fields) + " },"


HEADER = """local addonName, addon = ...

-- ============================================================================================================== --
-- GENERATED by tools/questlines/scrape.py lua from Wowhead guide and quest pages. Do not edit by hand: run it again.
-- Pre-BiS quest lines for the "Quests" tab. Ids and numbers only; names come from the viewer's client.
--   lines[i]       = { key, title = { [locale] = text } (from sources.json), parts = { { steps = { { quests = { { id, side = "A"|"H"|nil, class = token|nil } } } } } },
--                      sets = { [CLASS] = { reward itemID, ... } } }
--                    a step's quests that fit the viewer (side nil or theirs, class nil or theirs; a quest limited to
--                    their class wins over the open ones) are all needed, in any order.
--   quests[id]     = { side, zone = area id of the quest (the place for a giver/ender without one),
--                      giver = place|nil (nil: offered automatically, no start known),
--                      ender = place|nil (nil: same as giver), need = { { itemID, count } },
--                      money = copper, reward = { itemID }, choice = { itemID } (one of them) }
--                    place = { npc|object|item = id, zone = area id, x, y = map percent } (zone/x/y may be missing)
--   sources[item]  = how a needed item is got when no recipe makes it: "c" created by a spell (a profession or
--                    combining parts), "v" vendor, "d" drop,
--                    "o" object/container, "q" quest reward
-- ============================================================================================================== --
"""


def to_lua(lines: list[tuple[dict, dict]]) -> str:
    """lines: [(parsed_guide, quests_json)] in sources.json order -> the whole file, stable and sorted."""
    all_quests: dict[int, dict] = {}
    all_sources: dict[int, str] = {}
    for _, quests_json in lines:
        for key, page in quests_json["quests"].items():
            all_quests[int(key)] = page
        for key, kind in quests_json["sources"].items():
            if kind in SOURCE_KINDS:
                all_sources[int(key)] = kind
    out = [HEADER, "addon.QuestLineDataset = {", f"    version = {VERSION},", "    lines = {"]
    for parsed_guide, _ in lines:
        out += _lua_line(parsed_guide)
    out += ["    },", "    quests = {"]
    out += [_lua_quest(quest_id, all_quests[quest_id]) for quest_id in sorted(all_quests)]
    out += ["    },", "    sources = {"]
    out += [f'        [{item}] = "{all_sources[item]}",' for item in sorted(all_sources)]
    out += ["    },", "}", ""]
    return "\n".join(out)
