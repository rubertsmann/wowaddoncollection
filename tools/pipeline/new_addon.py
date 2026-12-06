"""Creates a new addon folder in the monorepo, already on the shared pipeline (build.py, deploy.py, the release skill).

Usage (from the repo root):
  python tools/pipeline/new_addon.py --name RaidNotes --title "Raid Notes" --notes "Short notes for the raid." [--slash rn]

Writes <folder>/ (default: the name in lower case) from tools/pipeline/templates/: <Name>.toc, Core/Base/Init.lua
(version + build flag), Core/Commands.lua (/<slash>, SavedVariables), tests/run.lua, tools/pipeline.json,
tools/curseforge.json (projectId still null), CHANGELOG.md (## Unreleased), README.md, .gitignore, features/INDEX.md,
bugs/INDEX.md; and adds the addon's row to the root README.md. Nothing is committed.
"""
import argparse
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wowpipe  # noqa: E402

TEMPLATES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "templates")
RENAMES = {"gitignore": ".gitignore"}   # stored without the dot so git does not apply it inside templates/


def render(text, values):
    for key, value in values.items():
        text = text.replace("{{%s}}" % key, value)
    left = re.findall(r"\{\{[A-Z]+\}\}", text)
    if left:
        raise wowpipe.PipelineError("template placeholder without a value: %s" % ", ".join(sorted(set(left))))
    return text


def pipeline_config(name):
    return {
        "name": name,
        "ship": [name + ".toc", "Core", "README.md"],
        "savedVariables": name + "DB",
        "dev": {"savedVariables": name + "DevDB"},
    }


def add_readme_row(root, folder, name, notes):
    path = os.path.join(root, "README.md")
    if not os.path.isfile(path):
        return False
    lines = wowpipe.read_text(path).split("\n")
    rows = [index for index, line in enumerate(lines) if line.startswith("| [`")]
    if not rows:
        return False
    row = "| [`%s/`](%s/README.md) | %s: %s | not released yet |" % (folder, folder, name, notes.rstrip("."))
    lines.insert(rows[-1] + 1, row)
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines))
    return True


def create(root, name, title, notes, folder=None, slash=None):
    if not re.match(r"^[A-Z][A-Za-z0-9]{2,40}$", name):
        raise wowpipe.PipelineError("--name must be CamelCase letters and digits (it becomes the TOC and AddOns folder name)")
    folder = folder or name.lower()
    slash = slash or folder
    if not re.match(r"^[a-z0-9]+$", folder) or not re.match(r"^[a-z0-9]+$", slash):
        raise wowpipe.PipelineError("--folder and --slash must be lower-case letters and digits")
    target = os.path.join(root, folder)
    if os.path.exists(target):
        raise wowpipe.PipelineError("%s already exists" % target)
    values = {"NAME": name, "TITLE": title, "NOTES": notes, "FOLDER": folder, "SLASH": slash, "UPPER": name.upper()}
    written = []
    for directory, _, names in os.walk(TEMPLATES):
        for file_name in names:
            source = os.path.join(directory, file_name)
            relative = os.path.relpath(source, TEMPLATES)
            relative = RENAMES.get(relative, relative)
            destination = os.path.join(target, render(relative, values))
            os.makedirs(os.path.dirname(destination), exist_ok=True)
            with open(destination, "w", encoding="utf-8", newline="\n") as handle:
                handle.write(render(wowpipe.read_text(source), values))
            written.append(os.path.relpath(destination, root).replace("\\", "/"))
    config_path = os.path.join(target, "tools", "pipeline.json")
    with open(config_path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(json.dumps(pipeline_config(name), indent=4) + "\n")
    written.append(os.path.relpath(config_path, root).replace("\\", "/"))
    if add_readme_row(root, folder, name, notes):
        written.append("README.md (row added)")
    return folder, sorted(written)


def main(argv=None):
    parser = argparse.ArgumentParser(description="Create a new addon on the shared pipeline.")
    parser.add_argument("--name", required=True, help="CamelCase addon name: TOC, AddOns folder, SavedVariables prefix")
    parser.add_argument("--title", help="the title in the AddOns list (default: the name)")
    parser.add_argument("--notes", required=True, help="one sentence for the AddOns list and the README")
    parser.add_argument("--folder", help="repo folder (default: the name in lower case)")
    parser.add_argument("--slash", help="slash command without / (default: the folder); the dev build adds 'd'")
    parser.add_argument("--root", default=wowpipe.REPO, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)
    try:
        folder, written = create(args.root, args.name, args.title or args.name, args.notes, args.folder, args.slash)
    except wowpipe.PipelineError as error:
        print("error: %s" % error, file=sys.stderr)
        return 1
    print("created %s/:\n  %s" % (folder, "\n  ".join(written)))
    print("next: cd %s && luajit tests/run.lua; python tools/pipeline/deploy.py %s; commit; set projectId in "
          "%s/tools/curseforge.json before the first upload" % (folder, folder, folder))
    return 0


if __name__ == "__main__":
    sys.exit(main())
