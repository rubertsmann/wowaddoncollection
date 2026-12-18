"""Parsing Wowhead item and spell pages into where an item comes from: ids and numbers only.

Pure functions over the page HTML (tested on fixtures without the network). Every list of a page is a
`new Listview({... id: '<tab>', ... data: [...]})`; only the tabs below are read, and only ids, zone ids and drop
chances are kept. Names and texts are dropped on purpose: the addon shows the client's own names.

Item page:  dropped-by (npc, zone, chance), sold-by (npc, zone), reward-from-q (quest), created-by-spell (spell)
Spell page: taught-by-npc (trainer npc, zone), taught-by-item (recipe item)
"""

from __future__ import annotations

import json
import re

# more creatures than this drop the item: a world drop, listed as w = 1 instead of every creature
WORLD_DROP_NPCS = 25
# Classic drop lines kept per item (the most likely first)
MAXIMUM_DROPS = 20

_LISTVIEW = re.compile(r"new Listview\(\{")
_TAB_ID = re.compile(r"""\bid:\s*['"]([a-z-]+)['"]""")
_DATA = re.compile(r"\bdata:\s*")
_LOOKAHEAD = 4000


def listviews(html: str) -> dict[str, list[dict]]:
    """Every listview of a page with a literal data array: tab id -> its entries (the first list of a tab wins)."""
    decoder = json.JSONDecoder()
    found: dict[str, list[dict]] = {}
    for match in _LISTVIEW.finditer(html):
        head = html[match.end():match.end() + _LOOKAHEAD]
        tab = _TAB_ID.search(head)
        data = _DATA.search(head)
        if not tab or not data or tab.group(1) in found:
            continue
        start = match.end() + data.end()
        if start >= len(html) or html[start] != "[":
            continue  # data: lv_comments0 and the like
        try:
            entries, _ = decoder.raw_decode(html, start)
        except ValueError:
            continue
        if isinstance(entries, list):
            found[tab.group(1)] = [entry for entry in entries if isinstance(entry, dict)]
    return found


def _id(value) -> int | None:
    return value if isinstance(value, int) and not isinstance(value, bool) and 0 < value <= 2147483647 else None


def _zone(entry: dict) -> int:
    location = entry.get("location")
    if isinstance(location, list):
        for zone in location:
            if _id(zone):
                return zone
    return 0


def _chance(entry: dict) -> float:
    override = entry.get("percentOverride")
    if isinstance(override, (int, float)) and not isinstance(override, bool) and 0 < override <= 100:
        return round(float(override), 2)
    count, outof = entry.get("count"), entry.get("outof")
    if isinstance(count, (int, float)) and isinstance(outof, (int, float)) and count > 0 and outof > 0:
        return round(min(100.0, 100.0 * count / outof), 2)
    return 0.0


def _ids(entries: list[dict]) -> list[int]:
    seen, ids = set(), []
    for entry in entries:
        value = _id(entry.get("id"))
        if value and value not in seen:
            seen.add(value)
            ids.append(value)
    return ids


def item_sources(html: str) -> dict:
    """{d: [[npc, zone, chance]], w: True?, v: [[npc, zone]], q: [quest], c: [spell]}, empty keys left out."""
    views = listviews(html)
    result: dict = {}
    drops = []
    for entry in views.get("dropped-by", []):
        npc = _id(entry.get("id"))
        if npc:
            drops.append([npc, _zone(entry), _chance(entry)])
    if len(drops) > WORLD_DROP_NPCS:
        result["w"] = True
    elif drops:
        drops.sort(key=lambda drop: (-drop[2], drop[0]))
        result["d"] = drops[:MAXIMUM_DROPS]
    vendors = [[npc, _zone(entry)] for entry in views.get("sold-by", []) if (npc := _id(entry.get("id")))]
    if vendors:
        result["v"] = sorted(vendors)
    quests = sorted(_ids(views.get("reward-from-q", [])))
    if quests:
        result["q"] = quests
    spells = sorted(_ids(views.get("created-by-spell", [])))
    if spells:
        result["c"] = spells
    return result


def spell_sources(html: str) -> dict:
    """{t: [[npc, zone]], i: [item]}: who teaches a recipe spell, empty keys left out."""
    views = listviews(html)
    result: dict = {}
    trainers = [[npc, _zone(entry)] for entry in views.get("taught-by-npc", []) if (npc := _id(entry.get("id")))]
    if trainers:
        result["t"] = sorted(trainers)
    teaching = sorted(_ids(views.get("taught-by-item", [])))
    if teaching:
        result["i"] = teaching
    return result


def read_list(text: str) -> tuple[list[int], list[int]]:
    """The item and spell ids of tools/item-sources.lua --list ("item <id>" / "spell <id>" lines)."""
    items, spells = [], []
    for line in text.splitlines():
        parts = line.split()
        if len(parts) == 2 and parts[1].isdigit():
            (items if parts[0] == "item" else spells if parts[0] == "spell" else []).append(int(parts[1]))
    return items, spells


def _lua_value(value) -> str:
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, float):
        return f"{value:g}"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, list):
        return "{ " + ", ".join(_lua_value(item) for item in value) + " }"
    if isinstance(value, dict):
        return "{ " + ", ".join(f"{key} = {_lua_value(item)}" for key, item in value.items()) + " }"
    raise TypeError(f"not a data value: {value!r}")


def to_lua(items: dict[int, dict], recipes: dict[int, dict]) -> str:
    """`return { items = ..., recipes = ... }` for tools/item-sources.lua --classic (sorted, ids and numbers only)."""
    lines = ["-- generated by tools/questlines/scrape.py items; read by tools/item-sources.lua --classic", "return {",
             "    items = {"]
    for item_id in sorted(items):
        if items[item_id]:
            lines.append(f"        [{item_id}] = {_lua_value(items[item_id])},")
    lines += ["    },", "    recipes = {"]
    for spell_id in sorted(recipes):
        if recipes[spell_id]:
            lines.append(f"        [{spell_id}] = {_lua_value(recipes[spell_id])},")
    lines += ["    },", "}"]
    return "\n".join(lines) + "\n"
