"""Builds the reproducible release zip <addon>/dist/<Name>-<version>.zip (one top-level <Name>/ folder).

Usage (from the repo root):
  python tools/pipeline/build.py guildgames                 # the release zip; the shipped files must be committed
  python tools/pipeline/build.py guildgames --check         # rebuilds in memory, compares with dist/, writes nothing
  python tools/pipeline/build.py guildgames --out C:/tmp/x  # a test build elsewhere (dist/ untouched)
  python tools/pipeline/build.py guildgames --allow-dirty --out ...   # include uncommitted/untracked files

The zip in dist/ is the released file: an existing zip with different bytes is never replaced without --force
(rebuilding the same commit gives the same bytes and is a no-op).
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wowpipe  # noqa: E402


def build(addon, allow_dirty=False):
    if not allow_dirty:
        dirty = wowpipe.dirty_files(addon)
        if dirty:
            raise wowpipe.PipelineError("uncommitted changes in shipped files (commit them, or --allow-dirty with --out):\n  "
                                        + "\n  ".join(dirty))
    wowpipe.run_prebuild(addon, log=lambda message: None)
    files = wowpipe.live_files(addon, wowpipe.collect(addon, untracked=allow_dirty))
    wowpipe.validate(addon, files, addon.name + ".toc", "live")
    return files, wowpipe.zip_bytes(files, addon.name)


def main(argv=None):
    parser = argparse.ArgumentParser(description="Build an addon's reproducible release zip.")
    parser.add_argument("addon", help="addon folder, e.g. guildgames")
    parser.add_argument("--check", action="store_true", help="compare with the zip in dist/, write nothing")
    parser.add_argument("--out", help="write the zip into this folder instead of <addon>/dist")
    parser.add_argument("--zip-version", help="only names the zip (default: the TOC version)")
    parser.add_argument("--allow-dirty", action="store_true", help="include uncommitted and untracked files")
    parser.add_argument("--force", action="store_true", help="replace a dist/ zip whose bytes differ")
    parser.add_argument("--root", default=wowpipe.REPO, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)
    try:
        addon = wowpipe.Addon(args.addon, args.root)
        if args.allow_dirty and not (args.out or args.check):
            raise wowpipe.PipelineError("--allow-dirty needs --out (or --check): dist/ holds only builds of a commit")
        files, data = build(addon, args.allow_dirty)
        version = args.zip_version or addon.version
        released = wowpipe.zip_path(addon, version)
        digest = wowpipe.sha256(data)
        if args.check:
            if not os.path.isfile(released):
                raise wowpipe.PipelineError("no %s to compare with" % released)
            with open(released, "rb") as handle:
                existing = handle.read()
            if existing != data:
                raise wowpipe.PipelineError("%s differs from a fresh build (sha256 %s vs %s)"
                                            % (released, wowpipe.sha256(existing), digest))
            print("reproducible: %s matches a fresh build (%d files, sha256 %s)" % (released, len(files), digest))
            return 0
        target = os.path.join(args.out, os.path.basename(released)) if args.out else released
        os.makedirs(os.path.dirname(target), exist_ok=True)
        if os.path.isfile(target):
            with open(target, "rb") as handle:
                existing = handle.read()
            if existing == data:
                print("unchanged: %s (%d files, sha256 %s)" % (target, len(files), digest))
                return 0
            if not args.force:
                raise wowpipe.PipelineError("%s exists with other bytes (a released zip?); --force replaces it" % target)
        with open(target, "wb") as handle:
            handle.write(data)
        print("built %s (%d files, %d KB, sha256 %s)" % (target, len(files), len(data) // 1024, digest))
        return 0
    except wowpipe.PipelineError as error:
        print("error: %s" % error, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
