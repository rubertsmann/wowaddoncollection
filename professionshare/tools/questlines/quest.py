"""Parsing one Wowhead quest page into ids and numbers: who starts and ends it, where, what it needs and gives.

Everything here is a pure function over the page HTML, so it is tested on fixtures without the network. Names and
texts are dropped on purpose: the addon shows the client's own names.
"""

from __future__ import annotations

import json
import re

import wowhead

# Wowhead's "side": 1 Alliance, 2 Horde, 3 both.
_SIDES = {1: "A", 2: "H"}
_ENDPOINT = re.compile(r"(Start|End):\s*\[url=/classic/(npc|object|item)=(\d+)")
_G_QUEST = re.compile(r"g_quests\[(\d+)\],\s*")
_MAPPER = re.compile(r"new Mapper\(\s*")
_ICON_LIST = re.compile(r'<table class="icon-list">(.*?)</table>', re.S)
_NEED_ROW = re.compile(r'/classic/item=(\d+)[^"]*"[^>]*>[^<]*</a>\s*<span class="icon-list-quantity-wrapper"'
                       r' data-icon-list-quantity="(\d+)"')
_MONEY = {"gold": 10000, "silver": 100, "copper": 1}
_MONEY_SPAN = re.compile(r'<span class="money(gold|silver|copper)">(\d+)</span>')
_QUEST_TAG = re.compile(r"\[quest=(\d+)")
_PROVIDED = re.compile(r"Provided items?:?\s*(?:</[^>]+>\s*)*$", re.I)


def _json_after(html: str, pattern: re.Pattern[str], want_id: str | None = None):
    decoder = json.JSONDecoder()
    for match in pattern.finditer(html):
        if want_id is not None and match.group(1) != want_id:
            continue
        try:
            value, _ = decoder.raw_decode(html, match.end())
        except ValueError:
            continue
        return value
    return None


def _endpoints(html: str) -> dict[str, dict]:
    """{'Start': {kind, id}, 'End': {...}} from the infobox ("Start: [url=/classic/npc=...]")."""
    found: dict[str, dict] = {}
    for block in wowhead.markup_blocks(html):
        for which, kind, ident in _ENDPOINT.findall(block.replace("\\/", "/")):
            found.setdefault(which, {"kind": kind, "id": int(ident)})
    return found


def _points(mapper: dict | None) -> dict[tuple[str, int], dict]:
    """(start|end, id) -> {zone, x, y} from the page map."""
    points: dict[tuple[str, int], dict] = {}
    for zone, data in ((mapper or {}).get("objectives") or {}).items():
        for level in data.get("levels") or []:
            for point in level:
                if point.get("point") not in ("start", "end") or "id" not in point:
                    continue
                key = (point["point"], int(point["id"]))
                place = {"zone": int(zone)}
                coord = point.get("coord") or []
                try:
                    place["x"], place["y"] = round(float(coord[0]), 1), round(float(coord[1]), 1)
                except (IndexError, TypeError, ValueError):
                    pass  # no spot on the map (e.g. inside an instance): the zone alone
                points.setdefault(key, place)
    return points


def _place(endpoint: dict | None, points: dict, which: str) -> dict | None:
    if not endpoint:
        return None
    place = {endpoint["kind"]: endpoint["id"]}
    place.update(points.get((which, endpoint["id"]), {}))
    return place


def _requirements(html: str) -> tuple[list[dict], int]:
    """Items and copper the quest asks for: the icon lists before the Description heading, minus provided items."""
    end = html.find(">Description</h2>")
    head = html if end < 0 else html[:end]
    need: list[dict] = []
    money = 0
    for match in _ICON_LIST.finditer(head):
        before = re.sub(r"\s+", " ", head[max(0, match.start() - 200):match.start()])
        if _PROVIDED.search(before):
            continue
        body = match.group(1)
        for item, qty in _NEED_ROW.findall(body):
            need.append({"item": int(item), "qty": int(qty)})
        if "Required money" in body:
            money += sum(_MONEY[unit] * int(n) for unit, n in _MONEY_SPAN.findall(body))
    return need, money


def _requires(html: str) -> list[int]:
    """Quest ids from the infobox "Requires" box (alternatives such as the faction pair are all listed)."""
    at = html.find(">Requires</th>")
    if at < 0:
        return []
    blocks = wowhead.markup_blocks(html[at:at + 4000])
    return [int(q) for q in _QUEST_TAG.findall(blocks[0])] if blocks else []


def parse(html: str, quest_id: int) -> dict:
    """The quest as ids: {id, side, zone, giver, ender, need, money, reward, requires}. Raises if it is not there."""
    data = _json_after(html, _G_QUEST, str(quest_id))
    if not isinstance(data, dict):
        raise ValueError(f"quest {quest_id}: no g_quests data on the page (blocked fetch or changed layout)")
    endpoints = _endpoints(html)
    points = _points(_json_after(html, _MAPPER))
    need, money = _requirements(html)
    rewards = [int(entry[0]) for entry in data.get("itemrewards") or []]
    choices = [int(entry[0]) for entry in data.get("itemchoices") or []]
    quest = {
        "id": quest_id,
        "side": _SIDES.get(data.get("side")),
        "zone": data.get("category") if isinstance(data.get("category"), int) and data["category"] > 0 else None,
        "giver": _place(endpoints.get("Start"), points, "start"),
        "ender": _place(endpoints.get("End"), points, "end"),
        "need": need,
        "money": money,
        "reward": rewards,
        "choice": choices,
        "requires": _requires(html),
    }
    if quest["ender"] == quest["giver"]:
        quest["ender"] = None
    return quest


# Item pages: which list tabs the page has tells where the item comes from.
_LISTVIEW_ID = re.compile(r"new Listview\(\{[^}]*?\bid:\s*'([a-z-]+)'")
SOURCE_TABS = (("created-by-spell", "c"), ("sold-by", "v"), ("dropped-by", "d"), ("contained-in-object", "o"),
               ("gathered-from-object", "o"), ("mined-from-object", "o"), ("contained-in-item", "o"),
               ("reward-from-q", "q"))


def item_source(html: str) -> str | None:
    """The easiest way to get an item, from its page: c(rafted), v(endor), d(rop), o(bject/container), q(uest)."""
    tabs = set(_LISTVIEW_ID.findall(html))
    for tab, kind in SOURCE_TABS:
        if tab in tabs:
            return kind
    return None
