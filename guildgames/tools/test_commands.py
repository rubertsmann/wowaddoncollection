"""Builds the dev build's list of in-game checks from tools/test_commands.txt and the verify.md files.

    python tools/test_commands.py           writes UI/TestChecks.lua (dev build only) and docs/test-commands.md
    python tools/test_commands.py --check   exit code 1 when a file is out of date or a check has no command

Every open checkbox and every NOT-VERIFIED row of a feature that is verifying or in progress needs a command.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "tools" / "test_commands.txt"
LUA = ROOT / "UI" / "TestChecks.lua"
DOC = ROOT / "docs" / "test-commands.md"
EXTRA_FEATURES = ["188"]            # marked done, with open boxes
OPEN_BUG = re.compile(r"verifying")
NEEDS = {
    "RESTART": "a full restart of the game after this build was installed",
    "INN": "stand at an innkeeper",
    "GUILD": "a second guild member online",
    "OTHER": "a second player of another guild with the same version",
    "DUNGEON": "be in a dungeon",
    "GROUP": "be in a group",
    "COMBAT": "get into combat with an enemy",
    "RELEASE": "only possible after the next release",
    "BROWSER": "the skills page in a browser",
    "PHONE": "the Play tab of the skills page on a phone",
    "DE": "the command switches the addon to German: /reload, then the same command again; back with /ggd locale auto",
}


def read(path):
    return path.read_text(encoding="utf-8-sig")


def clean(text):
    text = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", text)
    text = text.replace("`", "").replace("**", "")
    text = re.sub(r"^(?:[A-Z]?\d+[.:)]\s+)", "", text)
    text = text.replace("Survivor Dash", "Companion Surfer").replace("AZEcaught", "AzeCaught")   # older checks use the old names
    return re.sub(r"\s+", " ", text).strip()


def needs_text(text):
    words = re.sub(r"\b[A-Z]+\b", lambda m: NEEDS.get(m[0], m[0]) + ";", text)
    return re.sub(r";\s+(with|an?)\b", r" \1", words).strip(" ;")


def checklist(text):
    """[(number, ticked, text)] of every checkbox, in order"""
    items, current = [], None
    for line in text.splitlines():
        box = re.match(r"\s*- \[( |x|X)\] (.*)", line)
        if box:
            current = [len(items) + 1, box[1] != " ", box[2]]
            items.append(current)
        elif current and re.match(r"\s{2,}\S", line):
            current[2] += " " + line.strip()
        else:
            current = None
    return items


def open_rows(text):
    rows = set()
    for line in text.splitlines():
        if line.startswith("| ") and "NOT-VERIFIED" in line:
            name = line.split("|")[1].strip()
            if name not in ("Level", "NOT-VERIFIED", "`NOT-VERIFIED`"):
                rows.add(name)
    return rows


def open_features():
    found = []
    for line in read(ROOT / "features" / "INDEX.md").splitlines():
        cells = re.match(r"\|\s*(\d{3})\s*\|\s*(.*?)\s*\|\s*(.*?)\s*\|", line)
        if cells and (re.match(r"verifying|in-progress", cells[3]) or cells[1] in EXTRA_FEATURES):
            found.append(cells[1])
    return found


def open_bugs():
    found = []
    for line in read(ROOT / "bugs" / "INDEX.md").splitlines():
        cells = re.match(r"\|\s*(B\d{3})\s*\|", line)
        if cells and OPEN_BUG.search(line):
            found.append(cells[1])
    return found


def parse():
    blocks = []
    for number, line in enumerate(read(SOURCE).splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("@"):
            _, feature, word, title = line.split(None, 3)
            blocks.append({"feature": feature, "word": word, "title": title, "rows": {}, "checks": []})
        elif line.startswith("rows:"):
            blocks[-1]["rows"] = dict(pair.rsplit("=", 1) for pair in line[5:].split())
        else:
            cells = [cell.strip() for cell in line.split("|", 3)] + ["", "", ""]
            variants = [[step.strip() for step in variant.split(";") if step.strip()] for variant in cells[1].split("//")]
            blocks[-1]["checks"].append({"id": cells[0].lstrip("+"), "extra": cells[0].startswith("+"), "line": number,
                                         "setup": [] if cells[1] == "-" else variants, "needs": needs_text(cells[2]), "text": cells[3]})
    return blocks


def complete(blocks):
    """fills the texts in; returns the problems"""
    problems, by_feature = [], {block["feature"]: block for block in blocks}
    words = [block["word"] for block in blocks]
    problems += [f"{word} is used twice" for word in {w for w in words if words.count(w) > 1}]
    for feature in open_features():
        if feature not in by_feature:
            problems.append(f"feature {feature} has no block")
    for block in blocks:
        feature = block["feature"]
        if feature == "bugs":
            have = {check["id"] for check in block["checks"]}
            problems += [f"bug {bug} has no check" for bug in open_bugs() if bug not in have]
            continue
        folder = next((ROOT / "features").glob(feature + "-*"))
        text = read(folder / "verify.md")
        items = {str(number): (ticked, body) for number, ticked, body in checklist(text)}
        block["checks"] = [c for c in block["checks"] if c["extra"] or not items.get(c["id"], (False,))[0]]
        have = {check["id"] for check in block["checks"]}
        for check in block["checks"]:
            if check["extra"]:
                continue
            if check["id"] not in items:
                problems.append(f"line {check['line']}: feature {feature} has no checkbox {check['id']}")
            elif not check["text"]:
                check["text"] = clean(items[check["id"]][1])
        problems += [f"feature {feature}: checkbox {n} has no command: {body[:80]}" for n, (ticked, body) in items.items()
                     if not ticked and n not in have]
        for row in sorted(open_rows(text)):
            if block["rows"].get(row) not in have:
                problems.append(f"feature {feature}: row {row} has no command")
        if not have:
            problems.append(f"feature {feature}: nothing left to check")
    return problems


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def build_lua(blocks):
    out = ["local addonName, addon = ...", "",
           "-- Generated by tools/test_commands.py from tools/test_commands.txt and the open checks: do not edit.",
           "if not addon.IS_DEVELOPMENT_BUILD then return end", "", "addon.TestChecks = {"]
    for block in blocks:
        out.append(f"    {{ feature = {lua_string(block['feature'])}, word = {lua_string(block['word'])}, "
                   f"title = {lua_string(block['title'])}, checks = {{")
        for check in block["checks"]:
            setup = ", ".join("{ " + ", ".join(map(lua_string, variant)) + " }" for variant in check["setup"])
            out.append(f"        {{ id = {lua_string(check['id'])}, setup = {{ {setup} }}, needs = {lua_string(check['needs'])},")
            out.append(f"            text = {lua_string(check['text'])} }},")
        out.append("    } },")
    return "\n".join(out + ["}", ""])


INTRO = """# Test commands: every open check of AzeCaught

Generated by `python tools/test_commands.py` from `tools/test_commands.txt` and the open checks of the features' `verify.md`.
Only the dev build has these commands.

| Command | What it does |
|---|---|
| `/ggd tests` | how far every feature is |
| `/ggd testshop` | lists the checks of one feature (`/ggd test 203` does the same) |
| `/ggd testshop 3` | prepares check 3 and says what to look at; run it again for the next variant, if it has one |
| `/ggd ok` | the check you ran last is fine |
| `/ggd fail <what went wrong>` | it is not |
| `/ggd next` | runs the next check without a result |
| `/ggd humanoid` | a humanoid companion joins your party, if it has none (boss books teach their own creature type) |
| `/ggd survivor <abilities and paths>` | a free Survivor run with exactly these, such as `/ggd survivor volcano=3 bolt=2+fire vitality pathmenu` |

The results are kept in the saved variables of the dev build (`testList`), which `/reload` writes to disk.
A command prepares what it can. What it cannot do for you, such as standing at an innkeeper, is in the "You need" column.

Not in the list: checks of finished features whose gaps were accepted when they were closed, and rows marked `READ-ONLY`
that only reason about code.
"""


def build_doc(blocks):
    total = sum(len(block["checks"]) for block in blocks)
    out = [INTRO, f"**{total} checks in {len(blocks)} groups.**", ""]
    for block in blocks:
        name = "Bugs" if block["feature"] == "bugs" else f"{block['feature']} {block['title']}"
        out += [f"## {name}: `/ggd {block['word']}`", "", "| Command | What to look at | You need |", "|---|---|---|"]
        for check in block["checks"]:
            cells = [f"`/ggd {block['word']} {check['id']}`", check["text"], check["needs"]]
            out.append("| " + " | ".join(cell.replace("|", "\\|") for cell in cells) + " |")
        out.append("")
    return "\n".join(out)


def main():
    blocks = parse()
    problems = complete(blocks)
    check_only = "--check" in sys.argv
    for path, content in ((LUA, build_lua(blocks)), (DOC, build_doc(blocks))):
        if check_only:
            if not path.exists() or read(path) != content:
                problems.append(f"{path.relative_to(ROOT).as_posix()} is out of date: python tools/test_commands.py")
        else:
            path.write_text(content, encoding="utf-8", newline="\n")
    for problem in problems:
        print("PROBLEM", problem)
    print(f"{sum(len(b['checks']) for b in blocks)} checks, {len(blocks)} groups, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main())
