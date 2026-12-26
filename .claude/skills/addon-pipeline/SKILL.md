---
name: addon-pipeline
description: Use when creating, scaffolding or starting a new addon in the wowaddons monorepo, or when building, zipping, packaging, deploying or installing any addon (GuildGames, ProfessionShare, FpvCigarette, ForeverBetterUIPlus, ...) into the game, or when tools/pipeline.json, tools/pipeline/*.py, the dev copy (<Name>-Dev), an embedded library (Libs/LibGuildSync) or "the game still runs old code" comes up.
---

# Addon pipeline (new addon, build, deploy)

One shared pipeline in `tools/pipeline/` (reference: `tools/pipeline/README.md`). Each addon has only a
`<addon>/tools/pipeline.json`; per-addon `package.ps1` / `deploy.ps1` no longer exist. Run commands from the repo
root; Python is `python` (3.10 on this machine), LuaJIT needs
`export PATH="$PATH:$(cygpath "$LOCALAPPDATA")/Programs/LuaJIT/bin"` in Git Bash.

| Job | Command |
|---|---|
| New addon | `python tools/pipeline/new_addon.py --name <CamelName> --notes "<one sentence>" [--title ..] [--slash ..]` |
| Into the game (dev copy) | `python tools/pipeline/deploy.py <addon>` (`--watch` while iterating) |
| Release zip | `python tools/pipeline/build.py <addon>` (release skill only, on the release commit) |
| Is the dist zip reproducible? | `python tools/pipeline/build.py <addon> --check` |
| Test zip of unfinished work | `python tools/pipeline/build.py <addon> --allow-dirty --out <scratch folder>` |
| Tests' repo side only | `python tools/pipeline/deploy.py <addon> --repo-only` (dev TOC + `Libs/LibGuildSync` link) |
| Upload | `powershell -File tools/pipeline/upload-curseforge.ps1 -Addon <addon> [-DryRun]` (release skill) |
| Pipeline's own tests | `python -m unittest discover -s tools/pipeline/tests` |

## New addon (checklist, in order)
1. Ask for what you cannot pick: the name (CamelCase, becomes TOC, AddOns folder and `<Name>DB`), one sentence of notes,
   the slash command. Folder defaults to the lower-case name.
2. `python tools/pipeline/new_addon.py ...` writes `<folder>/`: TOC, `Core/Base/Init.lua` (version + build flag),
   `Core/Commands.lua`, `tests/run.lua`, `tools/pipeline.json` (with a `dev` build), `tools/curseforge.json`
   (`projectId: null`), CHANGELOG (`## Unreleased`), README, `.gitignore`, `features/INDEX.md`, `bugs/INDEX.md`, and the
   root README row. Read what it printed.
3. `cd <folder> && luajit tests/run.lua` -> quote the `N passed, 0 failed` line.
4. `python tools/pipeline/deploy.py <folder>` -> `AddOns\<Name>-Dev`; in game `/<slash>d` prints the version (ask the
   user; that is IN-GAME evidence, never assume it).
5. The addon's actual functionality is a feature: plan it with `feature-workflow` (feature ids are monorepo-wide).
6. Commit with the `commit` skill (prefixed scope `feat(<folder>): ...`); no name, email or local path in files
   (`tools/githooks`).
7. Before the first upload the user creates the CurseForge project and gives the `projectId` for
   `tools/curseforge.json`. The first release goes through the `release` skill like every other.

Embedding LibGuildSync: copy the `Libs/` lines of `guildgames/GuildGames.toc` (LibStub, LibDeflate, CallbackHandler,
LibDataBroker, LibDBIcon must load first), copy those library folders from `guildgames/Libs/`, add `"Libs"` to `ship`
and the `embeds` entry from `guildgames/tools/pipeline.json`, then `deploy.py <folder> --repo-only` for the tests.

## Moving an existing addon onto the pipeline
Write `tools/pipeline.json` (ship = what its old package script zipped), then prove nothing changed: build with
`--allow-dirty --out <scratch>` and compare entry names and contents with the last released `dist/` zip (only files
committed after that release may differ). Then delete the old scripts and update its README.

## Rules
- `build.py` without `--out` writes the release file in `dist/`. Run it only in a release. It refuses uncommitted
  shipped files and refuses to replace a `dist/` zip with other bytes. Never answer that refusal with `--force`
  unless the user asked for that release to be rebuilt.
- The game runs a COPY. After an edit: deploy again (or `--watch`), then `/reload`. A TOC change (file added or
  removed, version bump) needs deploy plus a game restart. "My change does nothing in game" -> the copy is stale.
- `prebuild` in an addon's pipeline.json runs before deploy and build and stops them when it fails. GuildGames runs
  `npm test` in `survivor/` (is the generated Survivor.lua fresh; needs node and `npm ci` once): skill `guildgames-survivor-ts`.
- Never edit files inside the AddOns folder: the next deploy overwrites them.
- A new file must be in `ship` (directly or under a shipped folder) and listed in the TOC. Deploy takes untracked
  files; the release build takes only committed ones.
- `dev` in pipeline.json only for code that reads `## X-Build: dev` (own SavedVariables/slash/prefix). Without it the
  dev copy would share the live SavedVariables.
- `dev.only` in pipeline.json lists files only the dev copy gets (unchecked data): the release build and `deploy.py --live`
  leave out the file and its TOC line. The other code must work without them.
- `deploy.py` replaces a folder it did not create (CurseForge install, no `.wowpipe-deploy`) only with `--force`.
  Ask before using `--force` on the user's live addon.
- A change to `tools/pipeline/*.py` needs the pipeline's tests green, plus `build.py <addon> --check` for an addon with a
  released zip of its current TOC version.

## Related skills
`release` (version bump, build, tag, upload), `feature-workflow` (plan and verify the addon's features),
`bug-workflow` (a pipeline or deploy problem is a bug like any other), `commit`.
