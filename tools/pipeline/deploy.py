"""Copies an addon's working copy into the WoW Forever AddOns folder (real files, no links into the repo).

  addon with a "dev" section  -> AddOns\\<Name>-Dev: the dev build (generated <Name>-Dev.toc with its own title,
                                 "-dev" version, dev SavedVariables, "## X-Build: dev"; dev.replace swaps applied),
                                 so it runs next to the live AddOns\\<Name> (CurseForge, or --live)
  addon without one           -> AddOns\\<Name>: the working copy as it would ship

The copy holds exactly the build's files (the ship allow-list plus embeds, untracked files included): edit, re-run
(or keep --watch running), /reload. A TOC change (file added or removed, version bump) needs a game restart.
It also refreshes the repo side the tests read: the git-ignored <Name>-Dev.toc and the links for embeds
(Libs\\LibGuildSync -> ..\\libguildsync\\LibGuildSync).

Usage (from the repo root):
  python tools/pipeline/deploy.py guildgames                 # dev copy
  python tools/pipeline/deploy.py guildgames --watch         # dev copy, re-copied on every save (Ctrl+C stops)
  python tools/pipeline/deploy.py professionshare --with probe
  python tools/pipeline/deploy.py guildgames --live [--force]   # also install dist/<Name>-<version>.zip as AddOns\\<Name>
  python tools/pipeline/deploy.py guildgames --repo-only     # only the dev TOC and embed links (tests, CI)
  [--wow-dir "C:\\Program Files (x86)\\World of Warcraft"]
A folder this script did not create (no .wowpipe-deploy marker) is replaced only with --force; an old junction is
replaced by a copy and the repo behind it is not touched.
"""
import argparse
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wowpipe  # noqa: E402


def prepare_repo(addon, log=print):
    for embed in addon.embeds:
        link = os.path.join(addon.dir, embed["to"].replace("/", os.sep))
        source = addon.embed_source(embed)
        if os.path.exists(link) or wowpipe.is_link(link):
            continue
        if not os.path.isdir(source):
            raise wowpipe.PipelineError("embed source missing: %s" % source)
        os.makedirs(os.path.dirname(link), exist_ok=True)
        wowpipe.make_junction(link, source)
        log("linked %s -> %s (git-ignored, for the tests)" % (link, source))
    if addon.dev:
        toc = wowpipe.dev_toc(addon, wowpipe.read_text(addon.toc_path)).encode("utf-8")
        path = os.path.join(addon.dir, addon.dev_name + ".toc")
        if wowpipe.write_if_changed(path, toc):
            log("generated %s" % path)


def dev_build(addon):
    files = wowpipe.collect(addon, untracked=True)
    if addon.dev:
        files = wowpipe.dev_files(addon, files)
        wowpipe.validate(addon, files, addon.dev_name + ".toc", "dev")
        return addon.dev_name, files
    wowpipe.validate(addon, files, addon.name + ".toc", "live")
    return addon.name, files


def deploy_once(addon, addons, force, companions, log=print):
    wowpipe.run_prebuild(addon, log)
    folder, files = dev_build(addon)
    changed, removed = wowpipe.sync(files, os.path.join(addons, folder), force, log)
    log("%s: %d files, %d written, %d removed" % (folder, len(files), changed, removed))
    for name in companions:
        companion = addon.companions.get(name)
        if not companion:
            raise wowpipe.PipelineError("no companion '%s' in %s/tools/pipeline.json (known: %s)"
                                        % (name, addon.folder, ", ".join(addon.companions) or "none"))
        source = os.path.join(addon.dir, companion["from"].replace("/", os.sep))
        extra = {}
        for relative in wowpipe.git_files(source, ["."], True):
            with open(os.path.join(source, relative), "rb") as handle:
                extra[relative] = wowpipe.normalize(relative, handle.read())
        changed, removed = wowpipe.sync(extra, os.path.join(addons, companion["folder"]), force, log)
        log("%s: %d files, %d written, %d removed" % (companion["folder"], len(extra), changed, removed))
    return folder, files


def install_live(addon, addons, force, log=print):
    path = wowpipe.zip_path(addon)
    if not os.path.isfile(path):
        raise wowpipe.PipelineError("no %s: python tools/pipeline/build.py %s" % (path, addon.folder))
    files = wowpipe.read_zip(path, addon.name)
    wowpipe.validate(addon, files, addon.name + ".toc", "live")
    target = os.path.join(addons, addon.name)
    changed, removed = wowpipe.sync(files, target, force, log)
    log("installed %s into %s (%d written, %d removed)" % (os.path.basename(path), target, changed, removed))


def main(argv=None):
    parser = argparse.ArgumentParser(description="Copy an addon into the WoW Forever AddOns folder.")
    parser.add_argument("addon", help="addon folder, e.g. guildgames")
    parser.add_argument("--wow-dir", default=os.environ.get("WOW_DIR", wowpipe.DEFAULT_WOW_DIR))
    parser.add_argument("--with", dest="companions", action="append", default=[], help="also copy a companion folder")
    parser.add_argument("--live", action="store_true", help="also install dist/<Name>-<version>.zip as AddOns\\<Name>")
    parser.add_argument("--force", action="store_true", help="replace a folder this script did not create")
    parser.add_argument("--watch", action="store_true", help="keep copying changes until Ctrl+C")
    parser.add_argument("--repo-only", action="store_true", help="only the dev TOC and embed links in the repo")
    parser.add_argument("--root", default=wowpipe.REPO, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)
    try:
        addon = wowpipe.Addon(args.addon, args.root)
        prepare_repo(addon)
        if args.repo_only:
            return 0
        addons = wowpipe.addons_dir(args.wow_dir)
        folder, files = deploy_once(addon, addons, args.force, args.companions)
        if args.live:
            if not addon.dev:
                raise wowpipe.PipelineError("%s has no dev build: --live would overwrite the copy just made" % addon.folder)
            install_live(addon, addons, args.force)
        toc = files.get(folder + ".toc")
        print("the game runs the copy: after an edit re-run this (or keep --watch running), then /reload;"
              " a TOC change needs a game restart.")
        if not args.watch:
            return 0
        print("watching %s (Ctrl+C stops)" % addon.dir)
        while True:
            time.sleep(1)
            try:
                prepare_repo(addon, log=lambda message: None)
                _, latest = dev_build(addon)
                if latest == files:
                    continue
                stamp = time.strftime("%H:%M:%S")
                folder, files = deploy_once(addon, addons, False, args.companions,
                                            log=lambda message: print("[%s] %s" % (stamp, message)))
                if files.get(folder + ".toc") != toc:
                    toc = files.get(folder + ".toc")
                    print("[%s] the TOC changed: restart the game (/reload does not re-read it)" % stamp)
            except wowpipe.PipelineError as error:
                print("[%s] not copied: %s" % (time.strftime("%H:%M:%S"), error), file=sys.stderr)
    except wowpipe.PipelineError as error:
        print("error: %s" % error, file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        return 0


if __name__ == "__main__":
    sys.exit(main())
