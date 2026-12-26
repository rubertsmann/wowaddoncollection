# tools/pipeline: build, deploy and upload for every addon

Python 3.8+ (standard library only) plus one PowerShell script for CurseForge. Run everything from the repo root. Each
addon describes itself in `<addon>/tools/pipeline.json`; there are no per-addon build or deploy scripts.

| Command | Does |
|---|---|
| `python tools/pipeline/new_addon.py --name RaidNotes --notes "..." [--title "Raid Notes"] [--slash rn]` | creates `raidnotes/` already set up for all of the below (templates in `templates/`) and adds its row to the root README |
| `python tools/pipeline/build.py <addon>` | the release zip `<addon>/dist/<Name>-<version>.zip` from the **committed** files |
| `python tools/pipeline/build.py <addon> --check` | rebuilds in memory and compares with the zip in `dist/` (reproducibility check) |
| `python tools/pipeline/build.py <addon> --allow-dirty --out <folder>` | a test zip with uncommitted files, outside `dist/` |
| `python tools/pipeline/deploy.py <addon> [--watch]` | copies the working copy into `<WoW>\_forever_\Interface\AddOns` (dev build if the addon has one) |
| `python tools/pipeline/deploy.py <addon> --live [--force]` | also installs the `dist/` zip of the TOC version as the live addon |
| `python tools/pipeline/deploy.py professionshare --with probe` | also copies a companion folder (`companions` in pipeline.json) |
| `python tools/pipeline/deploy.py <addon> --repo-only` | only the repo side the tests need: `<Name>-Dev.toc` and embed links |
| `powershell -File tools/pipeline/upload-curseforge.ps1 -Addon <addon> [-DryRun]` | uploads the `dist/` zip (settings `<addon>/tools/curseforge.json`) |
| `python -m unittest discover -s tools/pipeline/tests` | the pipeline's own tests |

`--wow-dir` (or `$env:WOW_DIR`) overrides `C:\Program Files (x86)\World of Warcraft`.

## Reproducible
A zip is a pure function of the shipped file contents: entries sorted, every date 1980-01-01, fixed permissions, CRLF
turned into LF in text files (`.lua .toc .xml .md .txt .json`), deflate level 9. Only git-tracked files ship (`git
ls-files`), so ignored leftovers never do, and `build.py` refuses uncommitted changes in shipped paths. Same commit, same
bytes: rebuilding a release is a no-op, and a `dist/` zip with other bytes is never replaced without `--force`.

## Copy, not links
`deploy.py` writes real files into the AddOns folder and marks the folder with `.wowpipe-deploy`. Every run writes only
the changed files and deletes the ones that no longer ship. The game runs that copy: after an edit, re-run deploy (or
keep `--watch` running), then `/reload`. A TOC change needs a game restart. An old junction at the target is removed
(only the link; the repo is not touched). A folder without the marker (a CurseForge install) is replaced only with
`--force`.

## pipeline.json
```json
{
    "name": "GuildGames",
    "ship": ["GuildGames.toc", "Bindings.xml", "Core", "Locales", "UI", "Libs", "README.md"],
    "savedVariables": "GuildGamesDB",
    "embeds": [{ "from": "../libguildsync/LibGuildSync", "to": "Libs/LibGuildSync" }],
    "dev": {
        "savedVariables": "GuildGamesDevDB",
        "replace": { "Bindings.xml": [["\"GUILDGAMES\"", "\"GUILDGAMESDEV\""]] }
    },
    "companions": { "probe": { "from": "dev/Probe", "folder": "Probe" } }
}
```
- `name`: TOC base name and AddOns folder. `ship`: the allow-list (files and folders) that goes into the zip.
- `savedVariables` (optional): the live TOC must declare exactly this.
- `embeds` (optional): folders from elsewhere in the monorepo, copied in as real files. In the repo, `deploy.py` makes the
  target a git-ignored junction so the offline tests can load it.
- `dev` (optional): `deploy.py` installs `<Name>-Dev` with a generated `<Name>-Dev.toc` (title: the live title + ` (dev)`, version
  `-dev`, these SavedVariables, `## X-Build: dev`) next to the live addon. Only for code that reads the build flag (see
  `Core/Base/Init.lua`); without `dev`, deploy installs the working copy under the live name. `replace`: text swaps per
  file for the dev copy; a swap whose text is gone stops the deploy.

## Checks (build and deploy)
Single top-level folder, forward slashes; every file the TOC lists and every `<Script file>` / `<Include file>` of a
shipped XML is in the build; the live TOC has no `## X-Build`; no `-Dev.toc` ships; the dev TOC has exactly the dev
SavedVariables and one `## X-Build: dev`.
