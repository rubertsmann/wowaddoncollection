"""Quest line scraper for ProfessionShare's "Quests" tab (pre-BiS quest lines).

Usage (from professionshare/tools/questlines, Python 3.10+, stdlib only):
    python scrape.py guide  [--key KEY] [--refresh]  fetch + parse each guide of sources.json -> out/<key>.guide.json
    python scrape.py quests [--key KEY] [--refresh] [--browser]
                                                     fetch the quest and item pages of each parsed guide
                                                     -> out/<key>.quests.json
    python scrape.py lua                              all lines -> ../../Core/Data/QuestLineDataset.lua, and per line a
                                                     full out/<key>.report.md (guide, page, chain and place checks)
    python scrape.py show --key KEY --class SHAMAN --side H
                                                     one character's steps and needed items, to check a line by hand
    python scrape.py items [--refresh] [--browser] [--no-spells]
                                                     the item and recipe spell pages of out/items.list.txt (written by
                                                     `luajit tools/item-sources.lua --list`, from professionshare/)
                                                     -> out/items.sources.lua for `tools/item-sources.lua --classic`

--browser fetches through a visible Chrome window (browser.py, needs `pip install playwright`): when Wowhead shows its
bot check, the person at the screen solves it there and the run goes on. Code never solves or skips a check.

`lua` and `show` read only out/ and never fetch. Pages are cached in .cache/ (see wowhead.py); --refresh fetches them again. Exit code 1 when a guide has no parts or a
quest page cannot be parsed, 2 when Wowhead answered with a bot challenge: the run stops at once, everything fetched so
far stays cached, and a later run resumes. Never work around a challenge.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import dataset  # noqa: E402
import guide  # noqa: E402
import items  # noqa: E402
import quest  # noqa: E402
import wowhead  # noqa: E402

QUEST_URL = "https://www.wowhead.com/classic/quest={}"
ITEM_URL = "https://www.wowhead.com/classic/item={}"
SPELL_URL = "https://www.wowhead.com/classic/spell={}"

OUT_DIR = os.path.join(HERE, "out")
DATASET_PATH = os.path.join(HERE, "..", "..", "Core", "Data", "QuestLineDataset.lua")
SIDES = ("A", "H")
# Classic: no Horde paladins, no Alliance shamans
NO_SUCH_CHARACTER = {("PALADIN", "H"), ("SHAMAN", "A")}


def load_sources(path: str = os.path.join(HERE, "sources.json")) -> list[dict]:
    with open(path, encoding="utf-8") as handle:
        lines = json.load(handle)["lines"]
    keys = [line["key"] for line in lines]
    duplicates = [key for key, count in Counter(keys).items() if count > 1]
    if duplicates:
        raise ValueError(f"duplicate keys in sources.json: {duplicates}")
    return lines


def guide_problems(parsed: dict) -> list[str]:
    """Things in a parsed guide that look wrong and need a person to check."""
    problems = []
    if not parsed["parts"]:
        problems.append("no parts with a 'Quests:' list found")
    for part in parsed["parts"]:
        for step in part["steps"]:
            where = f"part {part['n']} step {step['n']}"
            by_id: dict[int, list[str]] = {}
            for quest in step["quests"]:
                if "class" in quest:
                    by_id.setdefault(quest["id"], []).append(f"{quest['class']}/{quest.get('side', '-')}")
            for quest_id, owners in by_id.items():
                if len(owners) > 1:
                    problems.append(f"{where}: quest {quest_id} is linked for {', '.join(owners)} (guide typo?)")
    for class_token in guide.CLASSES.values():
        for side in SIDES:
            if (class_token, side) in NO_SUCH_CHARACTER:
                continue
            steps = guide.for_class(parsed, class_token, side)
            empty = [f"{s['part']}.{s['n']}" for s in steps if not s["quests"]]
            if empty and len(empty) < len(steps):
                problems.append(f"{class_token}/{side}: no quest for step(s) {', '.join(empty)}")
    return problems


def write_report(key: str, parsed: dict, problems: list[str], notes: list[str] | None = None) -> str:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, f"{key}.report.md")
    lines = [f"# {key}", "", f"- parts: {len(parsed['parts'])}",
             f"- steps: {sum(len(p['steps']) for p in parsed['parts'])}",
             f"- distinct quests: {len(guide.quest_ids(parsed))}",
             f"- reward sets: {', '.join(sorted(parsed.get('sets', {}))) or 'none'}", ""]
    if parsed.get("corrected"):
        lines += ["## Corrections applied", ""] + [f"- {fix}" for fix in parsed["corrected"]] + [""]
    lines += ["## Problems", ""]
    lines += [f"- {problem}" for problem in problems] or ["- none"]
    if notes is not None:
        lines += ["", "## Notes (prerequisites outside the line)", ""]
        lines += [f"- {note}" for note in notes] or ["- none"]
    with open(path, "w", encoding="utf-8") as handle:
        handle.write("\n".join(lines) + "\n")
    return path


def command_guide(args: argparse.Namespace) -> int:
    failed = False
    for source in load_sources():
        if args.key and source["key"] != args.key:
            continue
        html = wowhead.fetch(source["url"], refresh=args.refresh)
        parsed = guide.parse(wowhead.guide_markup(html), source["section"], source.get("sets"))
        parsed["corrected"] = guide.apply_corrections(parsed, source.get("corrections") or [])
        parsed["key"] = source["key"]
        parsed["url"] = source["url"]
        os.makedirs(OUT_DIR, exist_ok=True)
        with open(os.path.join(OUT_DIR, f"{source['key']}.guide.json"), "w", encoding="utf-8") as handle:
            json.dump(parsed, handle, indent=1)
        problems = guide_problems(parsed)
        report = write_report(source["key"], parsed, problems)
        steps = sum(len(p["steps"]) for p in parsed["parts"])
        for fix in parsed["corrected"]:
            print(f"  fixed: {fix}")
        print(f"{source['key']}: {len(parsed['parts'])} parts, {steps} steps, "
              f"{len(guide.quest_ids(parsed))} quests, {len(problems)} problem(s) -> {os.path.relpath(report, HERE)}")
        for problem in problems:
            print(f"  ! {problem}")
        failed = failed or not parsed["parts"]
    return 1 if failed else 0


def quest_problems(parsed_guide: dict, quests: dict[int, dict]) -> list[str]:
    """Guide and quest pages disagreeing: the side a step gives a quest against the side of its page."""
    problems = []
    for part in parsed_guide["parts"]:
        for step in part["steps"]:
            for entry in step["quests"]:
                page = quests.get(entry["id"])
                if page and entry.get("side") and page["side"] and entry["side"] != page["side"]:
                    problems.append(f"part {part['n']} step {step['n']}: quest {entry['id']} is {entry['side']} in "
                                    f"the guide but {page['side']} on its page")
    return problems


def command_quests(args: argparse.Namespace) -> int:
    for source in load_sources():
        if args.key and source["key"] != args.key:
            continue
        guide_path = os.path.join(OUT_DIR, f"{source['key']}.guide.json")
        if not os.path.exists(guide_path):
            print(f"{source['key']}: run `scrape.py guide` first ({os.path.relpath(guide_path, HERE)} missing)")
            return 1
        with open(guide_path, encoding="utf-8") as handle:
            parsed_guide = json.load(handle)
        ids = guide.quest_ids(parsed_guide)
        quests: dict[int, dict] = {}
        sources: dict[int, str | None] = {}
        try:
            for quest_id in ids:
                marker = f"g_quests[{quest_id}]"
                html = wowhead.fetch(QUEST_URL.format(quest_id), refresh=args.refresh,
                                     ready=lambda page, marker=marker: marker in page)
                quests[quest_id] = quest.parse(html, quest_id)
            items = sorted({need["item"] for q in quests.values() for need in q["need"]})
            for item_id in items:
                html = wowhead.fetch(ITEM_URL.format(item_id), refresh=args.refresh,
                                     ready=lambda page: "new Listview(" in page)
                sources[item_id] = quest.item_source(html)
        except wowhead.Blocked as blocked:
            print(f"{source['key']}: stopped, {blocked}")
            print(f"  {len(quests)}/{len(ids)} quest pages and {len(sources)} item pages done and cached; "
                  "run again later to resume")
            return 2
        except ValueError as error:
            print(f"{source['key']}: {error}")
            return 1
        problems = quest_problems(parsed_guide, quests)
        out = {"key": source["key"], "quests": {str(k): v for k, v in quests.items()},
               "sources": {str(k): v for k, v in sources.items()}, "problems": problems}
        with open(os.path.join(OUT_DIR, f"{source['key']}.quests.json"), "w", encoding="utf-8") as handle:
            json.dump(out, handle, indent=1)
        unknown = [item for item, kind in sources.items() if kind is None]
        print(f"{source['key']}: {len(quests)} quests, {len(sources)} needed items "
              f"({len(unknown)} without a known source), {len(problems)} problem(s)")
        for problem in problems:
            print(f"  ! {problem}")
    return 0


def _load_out(key: str) -> tuple[dict, dict] | None:
    paths = [os.path.join(OUT_DIR, f"{key}.{kind}.json") for kind in ("guide", "quests")]
    missing = [os.path.relpath(path, HERE) for path in paths if not os.path.exists(path)]
    if missing:
        print(f"{key}: missing {', '.join(missing)}: run `scrape.py guide` and `scrape.py quests` first")
        return None
    loaded = []
    for path in paths:
        with open(path, encoding="utf-8") as handle:
            loaded.append(json.load(handle))
    return loaded[0], loaded[1]


def _quests_by_id(quests_json: dict) -> dict[int, dict]:
    return {int(key): page for key, page in quests_json["quests"].items()}


def command_lua(args: argparse.Namespace) -> int:
    lines = []
    for source in load_sources():
        loaded = _load_out(source["key"])
        if loaded is None:
            return 1
        parsed_guide, quests_json = loaded
        parsed_guide["title"] = source.get("title")
        quests = _quests_by_id(quests_json)
        problems = (guide_problems(parsed_guide) + quests_json["problems"]
                    + dataset.chain_problems(parsed_guide, quests) + dataset.location_problems(parsed_guide, quests)
                    + dataset.reward_set_problems(parsed_guide, quests))
        notes = dataset.outside_requires(parsed_guide, quests)
        report = write_report(source["key"], parsed_guide, problems, notes)
        print(f"{source['key']}: {len(quests)} quests, {len(problems)} problem(s), {len(notes)} note(s) "
              f"-> {os.path.relpath(report, HERE)}")
        for problem in problems:
            print(f"  ! {problem}")
        lines.append((parsed_guide, quests_json))
    text = dataset.to_lua(lines)
    with open(DATASET_PATH, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)
    print(f"wrote {os.path.normpath(os.path.relpath(DATASET_PATH, HERE))} ({len(lines)} line(s))")
    return 0


def command_show(args: argparse.Namespace) -> int:
    loaded = _load_out(args.key)
    if loaded is None:
        return 1
    parsed_guide, quests_json = loaded
    view = dataset.class_view(parsed_guide, _quests_by_id(quests_json), args.class_token.upper(), args.side.upper())
    for step in view:
        needs = ", ".join(f"{item} x{qty}" for item, qty in step["need"]) or "-"
        print(f"{step['part']}.{step['n']}: quest {', '.join(map(str, step['quests'])) or '(none)'}  needs {needs}")
    return 0


def command_items(args: argparse.Namespace) -> int:
    list_path = os.path.join(OUT_DIR, "items.list.txt")
    if not os.path.exists(list_path):
        print(f"run `luajit tools/item-sources.lua --list` from professionshare/ first ({os.path.relpath(list_path, HERE)} missing)")
        return 1
    with open(list_path, encoding="utf-8") as handle:
        item_ids, spell_ids = items.read_list(handle.read())
    if args.no_spells:
        spell_ids = []
    item_sources: dict[int, dict] = {}
    recipe_sources: dict[int, dict] = {}
    try:
        for item_id in item_ids:
            html = wowhead.fetch(ITEM_URL.format(item_id), refresh=args.refresh, ready=lambda page: "new Listview(" in page)
            item_sources[item_id] = items.item_sources(html)
        for spell_id in spell_ids:
            html = wowhead.fetch(SPELL_URL.format(spell_id), refresh=args.refresh, ready=lambda page: "new Listview(" in page)
            recipe_sources[spell_id] = items.spell_sources(html)
    except wowhead.Blocked as blocked:
        print(f"items: stopped, {blocked}")
        print(f"  {len(item_sources)}/{len(item_ids)} item pages and {len(recipe_sources)}/{len(spell_ids)} spell pages "
              "done and cached; run again later to resume")
        return 2
    out_path = os.path.join(OUT_DIR, "items.sources.lua")
    with open(out_path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(items.to_lua(item_sources, recipe_sources))
    known = sum(1 for entry in item_sources.values() if entry)
    print(f"items: {len(item_ids)} item pages ({known} with a source), {len(spell_ids)} spell pages "
          f"({sum(1 for entry in recipe_sources.values() if entry)} with a teacher) -> {os.path.relpath(out_path, HERE)}")
    print("next (from professionshare/): luajit tools/item-sources.lua --classic tools/questlines/out/items.sources.lua")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    guide_cmd = sub.add_parser("guide", help="fetch and parse the guides of sources.json")
    guide_cmd.add_argument("--key", help="only this line key")
    guide_cmd.add_argument("--refresh", action="store_true", help="fetch again instead of reading the cache")
    guide_cmd.set_defaults(run=command_guide)
    quests_cmd = sub.add_parser("quests", help="fetch and parse the quest and item pages of the parsed guides")
    quests_cmd.add_argument("--key", help="only this line key")
    quests_cmd.add_argument("--refresh", action="store_true", help="fetch again instead of reading the cache")
    quests_cmd.add_argument("--browser", action="store_true",
                            help="fetch through a visible Chrome window; you solve a bot check there yourself")
    quests_cmd.set_defaults(run=command_quests)
    lua_cmd = sub.add_parser("lua", help="write Core/Data/QuestLineDataset.lua and the reports from out/")
    lua_cmd.set_defaults(run=command_lua)
    show_cmd = sub.add_parser("show", help="one character's steps and needed items")
    show_cmd.add_argument("--key", required=True, help="line key")
    show_cmd.add_argument("--class", dest="class_token", required=True, help="class token, e.g. SHAMAN")
    show_cmd.add_argument("--side", required=True, choices=["A", "H", "a", "h"], help="A or H")
    show_cmd.set_defaults(run=command_show)
    items_cmd = sub.add_parser("items", help="fetch and parse the item and recipe spell pages of out/items.list.txt")
    items_cmd.add_argument("--refresh", action="store_true", help="fetch again instead of reading the cache")
    items_cmd.add_argument("--no-spells", action="store_true", help="item pages only (no trainers / recipe items)")
    items_cmd.add_argument("--browser", action="store_true",
                           help="fetch through a visible Chrome window; you solve a bot check there yourself")
    items_cmd.set_defaults(run=command_items)
    args = parser.parse_args(argv)
    if getattr(args, "browser", False):
        import browser  # noqa: E402  (needs playwright)

        wowhead.browser = browser.BrowserSession()
        try:
            return args.run(args)
        finally:
            wowhead.browser.close()
            wowhead.browser = None
    return args.run(args)


if __name__ == "__main__":
    sys.exit(main())
