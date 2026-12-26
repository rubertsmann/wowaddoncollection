"""Shared build/deploy pipeline for every addon of the wowaddons monorepo (Python 3.8+, standard library only).

One description per addon, <addon>/tools/pipeline.json:
    {
      "name": "GuildGames",                       # the TOC base name and the folder name in AddOns
      "ship": ["GuildGames.toc", "Core", "README.md"],   # allow-list: files and folders that go into the zip
      "savedVariables": "GuildGamesDB",           # optional: the live TOC must declare exactly this
      "embeds": [{"from": "../libguildsync/LibGuildSync", "to": "Libs/LibGuildSync"}],   # optional: copied in as real files
      "dev": {                                    # optional: a separate dev addon (<Name>-Dev) next to the live one
        "savedVariables": "GuildGamesDevDB",
        "replace": {"Bindings.xml": [["\"GUILDGAMES\"", "\"GUILDGAMESDEV\""]]}   # optional: per-file text swaps
      },
      "companions": {"probe": {"from": "dev/Probe", "folder": "Probe"}},  # optional: extra folders, deploy --with probe
      "prebuild": [{"cwd": "survivor", "run": ["npm", "test"]}]   # optional: checks that must pass before build/deploy
    }

Every build is a pure function of the file contents: entries sorted, fixed timestamps (1980-01-01), fixed permissions,
CRLF -> LF in text files, deflate level 9. The same commit gives the same zip, byte for byte, on every machine.
build.py and deploy.py use the same file list (collect), so the dev copy in the game is exactly what would ship,
plus the dev TOC changes.
"""
import hashlib
import io
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import zipfile

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_WOW_DIR = r"C:\Program Files (x86)\World of Warcraft"
TEXT_EXTENSIONS = {".lua", ".toc", ".xml", ".md", ".txt", ".json"}
FIXED_DATE = (1980, 1, 1, 0, 0, 0)
DEPLOY_MARKER = ".wowpipe-deploy"   # written into every folder deploy.py owns; a folder without it is never replaced silently


class PipelineError(Exception):
    pass


# --- configuration --------------------------------------------------------------------------------------------------

class Addon:
    def __init__(self, folder, root=REPO):
        self.root = os.path.abspath(root)
        self.folder = folder.strip("/\\")
        self.dir = os.path.join(self.root, self.folder)
        path = os.path.join(self.dir, "tools", "pipeline.json")
        if not os.path.isfile(path):
            raise PipelineError("missing %s (every addon describes its build there)" % path)
        with open(path, encoding="utf-8") as handle:
            self.config = json.load(handle)
        self.name = self.config["name"]
        self.ship = list(self.config["ship"])
        self.embeds = list(self.config.get("embeds", []))
        self.dev = self.config.get("dev")
        self.companions = dict(self.config.get("companions", {}))
        self.prebuild = list(self.config.get("prebuild", []))
        self.toc_path = os.path.join(self.dir, self.name + ".toc")
        if not os.path.isfile(self.toc_path):
            raise PipelineError("missing %s" % self.toc_path)
        if self.name + ".toc" not in self.ship:
            raise PipelineError("%s.toc must be in 'ship' of %s/tools/pipeline.json" % (self.name, self.folder))

    @property
    def version(self):
        match = re.search(r"^## Version:\s*(\S+)\s*$", read_text(self.toc_path), re.M)
        if not match:
            raise PipelineError("no '## Version:' in %s" % self.toc_path)
        return match.group(1)

    @property
    def dev_name(self):
        return self.name + "-Dev"

    def embed_source(self, embed):
        return os.path.normpath(os.path.join(self.dir, embed["from"]))


def run_prebuild(addon, log=print):
    """Runs every prebuild check of the addon (e.g. generated files are current); the first failure stops the build.
    "{python}" in a command stands for this interpreter."""
    for step in addon.prebuild:
        command = [sys.executable if part == "{python}" else part for part in step["run"]]
        command[0] = shutil.which(command[0]) or command[0]   # npm is npm.cmd on Windows
        cwd = os.path.join(addon.dir, step.get("cwd", ".").replace("/", os.sep))
        try:
            result = subprocess.run(command, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        except OSError as error:
            raise PipelineError("prebuild '%s' in %s could not start: %s" % (" ".join(step["run"]), cwd, error))
        if result.returncode != 0:
            tail = result.stdout.decode("utf-8", "replace").strip().splitlines()[-15:]
            raise PipelineError("prebuild '%s' in %s failed (exit %d):\n  %s"
                                % (" ".join(step["run"]), cwd, result.returncode, "\n  ".join(tail)))
        log("prebuild ok: %s (%s)" % (" ".join(step["run"]), step.get("cwd", ".")))


def read_text(path):
    with open(path, "rb") as handle:
        return handle.read().decode("utf-8-sig")


# --- collecting the files -------------------------------------------------------------------------------------------

def git(args, cwd):
    result = subprocess.run(["git"] + args, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if result.returncode != 0:
        raise PipelineError("git %s failed: %s" % (" ".join(args), result.stderr.decode("utf-8", "replace").strip()))
    return result.stdout.decode("utf-8")


def git_files(directory, paths, untracked):
    """Files below `directory` (relative, forward slashes) that git knows: tracked, plus untracked-not-ignored ones
    when `untracked`. Ignored files (the generated dev TOC, the Libs/<embed> link, dist/) never ship."""
    args = ["ls-files", "-z", "--cached"] + (["--others", "--exclude-standard"] if untracked else []) + ["--"] + paths
    names = [name for name in git(args, directory).split("\0") if name]
    return sorted({name for name in names if os.path.isfile(os.path.join(directory, name))})


def dirty_files(addon):
    """Shipped paths with uncommitted changes (a release zip must come from a commit)."""
    lines = []
    for directory, paths in source_roots(addon):
        output = git(["status", "--porcelain", "--untracked-files=all", "--"] + paths, directory)
        lines += [line for line in output.splitlines() if line.strip()]
    return lines


def source_roots(addon):
    roots = [(addon.dir, addon.ship)]
    for embed in addon.embeds:
        roots.append((addon.embed_source(embed), ["."]))
    return roots


def normalize(name, data):
    if os.path.splitext(name)[1].lower() in TEXT_EXTENSIONS:
        return data.replace(b"\r\n", b"\n")
    return data


def collect(addon, untracked=False):
    """{relative path: bytes} of the live build: the ship allow-list plus the embeds, as real files."""
    files = {}
    embed_targets = [embed["to"].strip("/") + "/" for embed in addon.embeds]
    for name in git_files(addon.dir, addon.ship, untracked):
        if any(name.startswith(target) for target in embed_targets):
            continue   # the embed's link in the repo is ignored; its files come from the source below
        with open(os.path.join(addon.dir, name), "rb") as handle:
            files[name] = normalize(name, handle.read())
    for embed in addon.embeds:
        source = addon.embed_source(embed)
        if not os.path.isdir(source):
            raise PipelineError("embed source missing: %s" % source)
        for name in git_files(source, ["."], untracked):
            with open(os.path.join(source, name), "rb") as handle:
                files[embed["to"].strip("/") + "/" + name] = normalize(name, handle.read())
    missing = [item for item in addon.ship if not any(n == item or n.startswith(item.rstrip("/") + "/") for n in files)]
    if missing:
        raise PipelineError("shipped but not in git (commit or `git add` them): %s" % ", ".join(missing))
    return files


# --- dev variant ----------------------------------------------------------------------------------------------------

def dev_toc(addon, text):
    """The live TOC turned into the dev one: own title, -dev version, own SavedVariables, the build flag."""
    dev = addon.dev
    out = []
    for line in text.replace("\r\n", "\n").split("\n"):
        if line.startswith("## Title:"):
            out.append("## Title: %s (dev)" % line[len("## Title:"):].strip())
        elif line.startswith("## Notes:"):
            out.append("## Notes: [DEV BUILD] " + line[len("## Notes:"):].strip())
        elif re.match(r"^## Version:", line):
            out.append("## Version: %s-dev" % line.split(":", 1)[1].strip())
        elif line.startswith("## SavedVariables:"):
            out.append("## SavedVariables: " + dev["savedVariables"])
            out.append("## X-Build: dev")   # the build flag Core/Base/Init.lua (LibGuildSync Addon.Setup) reads
        elif line.startswith("## X-Website:"):
            continue
        else:
            out.append(line)
    result = "\n".join(out).rstrip("\n") + "\n"
    # invariants: a dev TOC that kept the live SavedVariables or lost the flag would let dev and live share state
    saved = re.findall(r"^## SavedVariables:.*$", result, re.M)
    if saved != ["## SavedVariables: " + dev["savedVariables"]]:
        raise PipelineError("dev TOC must declare exactly '## SavedVariables: %s', found %s" % (dev["savedVariables"], saved))
    if len(re.findall(r"^## X-Build: dev$", result, re.M)) != 1:
        raise PipelineError("dev TOC must contain exactly one '## X-Build: dev'")
    live = addon.config.get("savedVariables")
    if live and re.search(r"\b%s\b" % re.escape(live), result):
        raise PipelineError("dev TOC still mentions the live %s" % live)
    return result


def live_files(addon, files):
    """The collected files without the ones only the dev build gets ("dev" > "only" in tools/pipeline.json): neither
    the file nor its TOC line is in the live build."""
    only = list((addon.dev or {}).get("only", []))
    if not only:
        return files
    out = dict(files)
    live_toc = addon.name + ".toc"
    lines = out[live_toc].decode("utf-8-sig").replace("\r\n", "\n").split("\n")
    for name in only:
        if name not in out:
            raise PipelineError("dev.only names %s, which is not in the repo" % name)
        del out[name]
        kept = [line for line in lines if line.strip().replace("\\", "/") != name]
        if len(kept) == len(lines):
            raise PipelineError("dev.only names %s, which %s does not list" % (name, live_toc))
        lines = kept
    out[live_toc] = "\n".join(lines).encode("utf-8")
    return out


def dev_files(addon, files):
    """The live file set turned into the dev addon: <Name>-Dev.toc instead of <Name>.toc, text swaps applied."""
    if not addon.dev:
        raise PipelineError("%s has no 'dev' section in tools/pipeline.json" % addon.folder)
    out = dict(files)
    live_toc = addon.name + ".toc"
    out[addon.dev_name + ".toc"] = dev_toc(addon, out.pop(live_toc).decode("utf-8-sig")).encode("utf-8")
    for name, pairs in addon.dev.get("replace", {}).items():
        if name not in out:
            raise PipelineError("dev.replace names %s, which does not ship" % name)
        text = out[name].decode("utf-8")
        for old, new in pairs:
            if old not in text:
                raise PipelineError("%s no longer contains %s (update dev.replace in tools/pipeline.json)" % (name, old))
            text = text.replace(old, new)
        out[name] = text.encode("utf-8")
    return out


# --- checks ---------------------------------------------------------------------------------------------------------

def toc_files(text):
    return [line.strip().replace("\\", "/") for line in text.replace("\r\n", "\n").split("\n")
            if line.strip() and not line.strip().startswith("#")]


def validate(addon, files, toc_name, variant):
    """Problems that would only show in the game: a TOC or XML naming a file that is not there, a dev TOC in the
    live zip, a live TOC with the dev flag, the wrong SavedVariables."""
    problems = []
    for name in files:
        if "\\" in name or name.startswith("/") or ".." in name.split("/"):
            problems.append("bad path: " + name)
    if toc_name not in files:
        raise PipelineError("%s missing from the %s build" % (toc_name, variant))
    toc = files[toc_name].decode("utf-8-sig")
    for listed in toc_files(toc):
        if listed not in files:
            problems.append("%s lists %s, which is not in the build" % (toc_name, listed))
    for name, data in files.items():
        if name.lower().endswith(".xml"):
            base = os.path.dirname(name)
            for ref in re.findall(r'<(?:Script|Include)\s+file="([^"]+)"', data.decode("utf-8-sig")):
                target = os.path.normpath(os.path.join(base, ref.replace("\\", "/"))).replace("\\", "/")
                if target not in files:
                    problems.append("%s loads %s, which is not in the build" % (name, ref))
    if variant == "live":
        if any(name.endswith("-Dev.toc") for name in files):
            problems.append("a dev TOC must not ship")
        if re.search(r"^## X-Build:", toc, re.M):
            problems.append("%s carries a build flag; the shipped TOC must be the live build" % toc_name)
        expected = addon.config.get("savedVariables")
        if expected and re.findall(r"^## SavedVariables:\s*(.+?)\s*$", toc, re.M) != [expected]:
            problems.append("%s must declare '## SavedVariables: %s'" % (toc_name, expected))
    if problems:
        raise PipelineError("%s build of %s is broken:\n  " % (variant, addon.name) + "\n  ".join(problems))


# --- the zip --------------------------------------------------------------------------------------------------------

def zip_bytes(files, top):
    """A reproducible zip: one top-level folder, sorted entries, fixed dates and permissions, no extra fields."""
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w") as archive:
        for name in sorted(files):
            info = zipfile.ZipInfo(top + "/" + name, date_time=FIXED_DATE)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.create_system = 3
            info.external_attr = (stat.S_IFREG | 0o644) << 16
            archive.writestr(info, files[name], compresslevel=9)
    return buffer.getvalue()


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def zip_path(addon, version=None):
    return os.path.join(addon.dir, "dist", "%s-%s.zip" % (addon.name, version or addon.version))


def read_zip(path, top):
    with zipfile.ZipFile(path) as archive:
        files = {}
        for info in archive.infolist():
            if info.is_dir():
                continue
            if not info.filename.startswith(top + "/"):
                raise PipelineError("%s: entry outside %s/: %s" % (path, top, info.filename))
            files[info.filename[len(top) + 1:]] = archive.read(info)
    return files


# --- copying into the game ------------------------------------------------------------------------------------------

def addons_dir(wow_dir):
    path = os.path.join(wow_dir, "_forever_", "Interface", "AddOns")
    if not os.path.isdir(path):
        raise PipelineError("AddOns folder not found: %s (pass --wow-dir)" % path)
    return path


def is_link(path):
    """A symlink or a directory junction (os.path.islink misses junctions before Python 3.12)."""
    try:
        info = os.lstat(path)
    except FileNotFoundError:
        return False
    if stat.S_ISLNK(info.st_mode):
        return True
    return bool(getattr(info, "st_file_attributes", 0) & getattr(stat, "FILE_ATTRIBUTE_REPARSE_POINT", 0))


def unlink_link(path):
    """Removes a link itself, never what it points to."""
    try:
        os.rmdir(path)   # directory junction / directory symlink: removes the reparse point only
    except OSError:
        os.unlink(path)


def remove_tree(path):
    """rmtree that never follows a link: a junction inside (Libs\\LibGuildSync -> the repo) is unlinked, not emptied."""
    if is_link(path):
        unlink_link(path)
        return
    for entry in os.scandir(path):
        if is_link(entry.path):
            unlink_link(entry.path)
        elif entry.is_dir(follow_symlinks=False):
            remove_tree(entry.path)
        else:
            os.chmod(entry.path, stat.S_IWRITE)
            os.unlink(entry.path)
    os.rmdir(path)


def sync(files, target, force=False, log=print):
    """Makes `target` hold exactly `files` (plus the deploy marker). Writes only changed files, deletes the rest.
    A link at `target` (the old junction setup) is replaced by a real folder; the repo behind it is not touched.
    A real folder without the marker (a CurseForge install, a hand-made folder) is replaced only with force."""
    if is_link(target):
        unlink_link(target)
        log("removed the old link %s (its target is untouched)" % target)
    elif os.path.isdir(target) and not os.path.isfile(os.path.join(target, DEPLOY_MARKER)):
        if not force:
            raise PipelineError("%s is a folder this pipeline did not create; --force replaces it" % target)
        remove_tree(target)
        log("replaced %s (--force)" % target)
    os.makedirs(target, exist_ok=True)
    changed = 0
    wanted = {name.replace("/", os.sep) for name in files}
    for name, data in files.items():
        path = os.path.join(target, name.replace("/", os.sep))
        try:
            with open(path, "rb") as handle:
                if handle.read() == data:
                    continue
        except (FileNotFoundError, IsADirectoryError, PermissionError):
            pass
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as handle:
            handle.write(data)
        changed += 1
    removed = prune(target, target, wanted)
    with open(os.path.join(target, DEPLOY_MARKER), "w", encoding="utf-8") as handle:
        handle.write("written by tools/pipeline/deploy.py; the folder is replaced on every deploy\n")
    return changed, removed


def prune(directory, top, wanted):
    """Deletes files below `directory` that are not wanted and the folders left empty. Never descends a link
    (os.walk follows junctions on Windows before Python 3.12): a link is unlinked."""
    removed = 0
    for entry in list(os.scandir(directory)):
        relative = os.path.relpath(entry.path, top)
        if is_link(entry.path):
            unlink_link(entry.path)
            removed += 1
        elif entry.is_dir(follow_symlinks=False):
            removed += prune(entry.path, top, wanted)
            if not os.listdir(entry.path):
                os.rmdir(entry.path)
        elif relative != DEPLOY_MARKER and relative not in wanted:
            os.unlink(entry.path)
            removed += 1
    return removed


def make_junction(link, target):
    if sys.platform == "win32":
        result = subprocess.run(["cmd", "/c", "mklink", "/J", link, target], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if result.returncode != 0:
            raise PipelineError("mklink /J %s failed: %s" % (link, result.stderr.decode("mbcs", "replace")))
    else:
        os.symlink(target, link, target_is_directory=True)


def write_if_changed(path, data):
    try:
        with open(path, "rb") as handle:
            if handle.read() == data:
                return False
    except FileNotFoundError:
        pass
    with open(path, "wb") as handle:
        handle.write(data)
    return True
