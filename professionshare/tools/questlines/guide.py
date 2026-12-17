"""Parse a Wowhead guide's markup into the generic quest line shape.

One shape for every guide (no guide-specific code):

    {
      "parts": [                      # one per [h3] that has an [h4]Quests:[/h4] list, in guide order
        {"n": 1, "steps": [           # one per numbered step "[ N ]", in guide order
          {"n": 1, "quests": [        # all quests of the step; several = do them all (any order)
            {"id": 8906, "side": "A", "class": "HUNTER"},   # side and class only when the quest is limited
          ]},
        ]},
      ],
      "sets": {"SHAMAN": [16667, ...]},  # optional: the reward set per class from a "set list" heading
    }

Recognised step forms (Wowhead guide conventions):
  - marker + quest:           [b][color=r3][ 2 ]:[/color][/b][quest=8921]
  - marker per faction:       ...[ 1 ]:... Alliance:[/color][quest=8922]   and the same N for Horde
  - marker + list of quests:  [b][color=r3][ 3 ]:[/color][/b] Title ... [li][quest=8963]: ... (all of them)
  - class variants:           a "Show All Class Quests" table after the step: per faction row, [url=/quest=ID]Class[/url]
                              and a note naming the class of the faction quests above ("the [b]Hunter[/b] versions").
"""

from __future__ import annotations

import re

CLASSES = {
    "warrior": "WARRIOR", "paladin": "PALADIN", "hunter": "HUNTER", "rogue": "ROGUE", "priest": "PRIEST",
    "shaman": "SHAMAN", "mage": "MAGE", "warlock": "WARLOCK", "druid": "DRUID",
}

_HEADING = re.compile(r"\[h([234])[^\]]*\](.*?)\[/h\1\]", re.S)
_TAG = re.compile(r"\[[^\]]*\]")
_STEP = re.compile(r"\[color=r3\]\[\s*(\d+)\s*\]:\[/color\]")
_QUEST = re.compile(r"\[quest=(\d+)[^\]]*\]")
_ITEM = re.compile(r"\[item=(\d+)[^\]]*\]")
_LI_QUEST = re.compile(r"\[li\]\s*\[quest=(\d+)[^\]]*\]")
_CLASS_LINK = re.compile(r"\[url=/(?:classic/)?quest=(\d+)[^\]]*\]\s*([A-Za-z]+)\s*\[/url\]")
_DEFAULT_CLASS = re.compile(r"linked above are the\s*(?:\[b\])?\s*([A-Za-z]+)\s*(?:\[/b\])?\s*version", re.I)
_ROW = re.compile(r"\[tr\](.*?)\[/tr\]", re.S)


def plain(text: str) -> str:
    """Heading text without markup tags."""
    return re.sub(r"\s+", " ", _TAG.sub("", text)).strip()


def headings(markup: str) -> list[dict]:
    return [
        {"level": int(m.group(1)), "text": plain(m.group(2)), "raw": m.group(2), "start": m.start(), "end": m.end()}
        for m in _HEADING.finditer(markup)
    ]


def section(markup: str, title: str) -> str:
    """The markup under the [h2] whose text contains `title`, up to the next [h2]."""
    marks = headings(markup)
    for index, mark in enumerate(marks):
        if mark["level"] == 2 and title.lower() in mark["text"].lower():
            end = next((m["start"] for m in marks[index + 1:] if m["level"] == 2), len(markup))
            return markup[mark["end"]:end]
    raise ValueError(f"section {title!r} not found; [h2] headings: {[m['text'] for m in marks if m['level'] == 2]}")


def _side(text: str) -> str | None:
    if re.search(r"side_alliance|Alliance\s*:", text):
        return "A"
    if re.search(r"side_horde|Horde\s*:", text):
        return "H"
    return None


def _class_variants(chunk: str) -> tuple[str | None, list[dict]]:
    """The class named for the faction quests above the table, and one entry per class link of the table."""
    default = _DEFAULT_CLASS.search(chunk)
    default_class = CLASSES.get(default.group(1).lower()) if default else None
    variants = []
    for row in _ROW.findall(chunk):
        side = _side(row)
        for quest_id, class_name in _CLASS_LINK.findall(row):
            token = CLASSES.get(class_name.lower())
            if token:
                variants.append({"id": int(quest_id), "side": side, "class": token})
    return default_class, variants


def _step_quests(chunk: str) -> list[dict]:
    """The quests of one step chunk (from its first marker to the next step or part)."""
    markers = list(_STEP.finditer(chunk))
    quests: list[dict] = []
    for marker in markers:
        line_end = chunk.find("\n", marker.end())
        line = chunk[marker.end(): line_end if line_end >= 0 else len(chunk)]
        found = _QUEST.search(line)
        if not found:
            continue
        before = line[: found.start()]
        if re.sub(r"Alliance|Horde|[\s:.]", "", _TAG.sub("", before)):
            continue
        quests.append({"id": int(found.group(1)), "side": _side(before)})
    if not quests:
        body = chunk[markers[-1].end():] if markers else chunk
        quests = [{"id": int(q), "side": None} for q in _LI_QUEST.findall(body)]
    default_class, variants = _class_variants(chunk)
    if variants:
        for quest in quests:
            if quest["side"] and default_class:
                quest["class"] = default_class
        quests.extend(variants)
    return _dedupe(quests)


def _dedupe(quests: list[dict]) -> list[dict]:
    seen, result = set(), []
    for quest in quests:
        key = (quest["id"], quest.get("side"), quest.get("class"))
        if key in seen:
            continue
        seen.add(key)
        result.append({k: v for k, v in quest.items() if v is not None})
    return result


def _steps(part: str) -> list[dict]:
    quests_heading = re.search(r"\[h4[^\]]*\]\s*Quests:?\s*\[/h4\]", part)
    if not quests_heading:
        return []
    body = part[quests_heading.end():]
    markers = list(_STEP.finditer(body))
    grouped: dict[int, list[tuple[int, int]]] = {}
    order: list[int] = []
    for index, marker in enumerate(markers):
        number = int(marker.group(1))
        start = body.rfind("\n", 0, marker.start()) + 1
        end = markers[index + 1].start() if index + 1 < len(markers) else len(body)
        end = body.rfind("\n", 0, end) + 1 if index + 1 < len(markers) else end
        if number not in grouped:
            grouped[number] = []
            order.append(number)
        grouped[number].append((start, end))
    steps = []
    for number in order:
        spans = grouped[number]
        chunk = body[spans[0][0]: spans[-1][1]]
        quests = _step_quests(chunk)
        if quests:
            steps.append({"n": number, "quests": quests})
    return steps


def parse_parts(markup: str) -> list[dict]:
    marks = [m for m in headings(markup) if m["level"] <= 3]
    parts = []
    for index, mark in enumerate(marks):
        if mark["level"] != 3:
            continue
        end = marks[index + 1]["start"] if index + 1 < len(marks) else len(markup)
        steps = _steps(markup[mark["end"]:end])
        if steps:
            parts.append({"n": len(parts) + 1, "title": mark["text"], "steps": steps})
    return parts


def parse_sets(markup: str, title: str) -> dict[str, list[int]]:
    """Per class item ids under the [h3] whose text contains `title`, one [h4] per class."""
    marks = headings(markup)
    sets: dict[str, list[int]] = {}
    for index, mark in enumerate(marks):
        if mark["level"] != 3 or title.lower() not in mark["text"].lower():
            continue
        following = marks[index + 1:]
        stop = next((m["start"] for m in following if m["level"] <= 3), len(markup))
        classes = [m for m in following if m["level"] == 4 and m["start"] < stop]
        for class_index, heading in enumerate(classes):
            token = CLASSES.get(heading["text"].lower())
            if not token:
                continue
            end = classes[class_index + 1]["start"] if class_index + 1 < len(classes) else stop
            items = []
            for item in _ITEM.findall(markup[heading["end"]:end]):
                if int(item) not in items:
                    items.append(int(item))
            sets[token] = items
    return sets


def parse(markup: str, section_title: str, sets_title: str | None = None) -> dict:
    body = section(markup, section_title)
    result = {"parts": parse_parts(body)}
    if sets_title:
        result["sets"] = parse_sets(body, sets_title)
    return result


def apply_corrections(parsed: dict, corrections: list[dict]) -> list[str]:
    """Fix guide mistakes listed in sources.json: {"part", "step", "class", "side", "id"} sets the quest of that class
    and side in that step (replacing the one the guide linked, or adding it). Returns what changed, for the report;
    raises when a correction names a step that does not exist (a stale correction after the guide changed)."""
    applied = []
    for fix in corrections:
        steps = [s for p in parsed["parts"] if p["n"] == fix["part"] for s in p["steps"] if s["n"] == fix["step"]]
        if not steps:
            raise ValueError(f"correction {fix}: no step {fix['part']}.{fix['step']} in the guide")
        quests = steps[0]["quests"]
        new = {"id": fix["id"], "side": fix["side"], "class": fix["class"]}
        for index, entry in enumerate(quests):
            if entry.get("class") == fix["class"] and entry.get("side") == fix["side"]:
                if entry["id"] != fix["id"]:
                    applied.append(f"step {fix['part']}.{fix['step']} {fix['class']}/{fix['side']}: quest "
                                   f"{entry['id']} -> {fix['id']} (sources.json correction)")
                quests[index] = new
                break
        else:
            quests.append(new)
            applied.append(f"step {fix['part']}.{fix['step']} {fix['class']}/{fix['side']}: quest {fix['id']} added "
                           f"(sources.json correction)")
    return applied


def quest_ids(parsed: dict) -> list[int]:
    ids: list[int] = []
    for part in parsed["parts"]:
        for step in part["steps"]:
            for quest in step["quests"]:
                if quest["id"] not in ids:
                    ids.append(quest["id"])
    return ids


def for_class(parsed: dict, class_token: str, side: str) -> list[dict]:
    """The steps one character does: per step the quests that fit its class and side."""
    steps = []
    for part in parsed["parts"]:
        for step in part["steps"]:
            quests = [q for q in step["quests"] if q.get("side") in (None, side) and q.get("class") in (None, class_token)]
            classed = [q for q in quests if q.get("class") == class_token]
            if classed:
                quests = classed
            steps.append({"part": part["n"], "n": step["n"], "quests": [q["id"] for q in quests]})
    return steps
