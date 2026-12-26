---
name: release
description: Release an addon of the wowaddons monorepo (ProfessionShare, GuildGames (AzeCaught), ...): version bump, notes, tests, commit, tag, push, zip, CurseForge upload. Use when the user asks to release, ship, publish or "create a new version" of an addon, or to upload one to CurseForge.
---

# Releasing an addon

Monorepo `wowaddons/` (remote `wowaddoncollection`, branch `master`). Each addon is a folder
(`professionshare`, `guildgames`, ...) built and deployed by the shared pipeline (`addon-pipeline` skill,
`tools/pipeline/`); a brand-new addon is created with that skill first and then released here like any other; `libguildsync` is a library embedded through the `Libs/LibGuildSync` links and has no
release of its own. A request to release counts as the request to commit, tag, push and upload that release; nothing
else (unrelated working-tree changes) goes into it unless the user says so.

## Pick the version
- Read `<addon>/CHANGELOG.md` "## Unreleased" and `git log <addon>/v<last>..HEAD -- <addon> libguildsync` (a library
  change ships in every addon that embeds it: mention it for each).
- Read `<addon>/bugs/INDEX.md` (if present): every bug in `verifying` whose fix is in this release gets `Fixed in`
  set to X.Y.Z (bug.md and the INDEX row); it becomes `fixed` only after its in-game confirmation (bug-workflow).
- Semver from what changed: fix only -> patch, new feature or protocol minor -> minor. Protocol/schema changes need the
  decisions written in the feature's spec (see `docs/protocol.md` of the addon).
- Nothing unreleased -> say so and stop.

## Steps (in order)
1. **Version, all places** (they must agree):
   - `<addon>/<Name>.toc` `## Version: X.Y.Z`
   - `<addon>/Core/Base/Init.lua` `fallbackVersion = "X.Y.Z"`
   - `<addon>/<Name>-Dev.toc`: generated and gitignored, never edit it by hand. Run `python tools/pipeline/deploy.py
     <addon>` (repo root) after the TOC bump: it regenerates the repo copy (`## Version: X.Y.Z-dev`) AND copies the dev
     build into the game's `AddOns\<Name>-Dev` folder, which the dev client reads (a skipped deploy leaves the dev build
     reporting an old version, e.g. 0.11.1-dev on a 0.13.0 repo). Check both files say `X.Y.Z-dev`; the game needs a
     restart. An addon without a `dev` section in `tools/pipeline.json` has no dev TOC (deploy copies it under its own name).
2. **Developer changelog:** `## Unreleased` -> `## X.Y.Z (YYYY-MM-DD, protocol P, schema S[, LibGuildSync MINOR M])`
   (date from the system, never guessed).
3. **Player notes:** a new section at the TOP of `<addon>/RELEASE_NOTES.md`: `# <Name> X.Y.Z`, then plain English
   paragraphs in player language (what changes for them, whether everyone must update). English only: no `**English:**`
   label, no German or other translation (older sections keep theirs; leave them as they are). No internals, no
   MINOR/protocol numbers, no real character or realm names. This section is the CurseForge changelog.
   ProfessionShare and GuildGames also show the history in game: add `{ version = "X.Y.Z", date = "YYYY-MM-DD", lines = { ... } }`
   at the TOP of `<addon>/Core/Data/ChangeLog.lua` (1-5 English lines for players, each <= 90 characters, no
   `|` codes). `tests/test_change_log.lua` fails until every CHANGELOG.md version has its entry, the newest is the TOC
   version and (GuildGames) each date matches its CHANGELOG.md heading.
4. **Tests:** (GuildGames first: `npm run build` and `npm test` in `guildgames/survivor`) `export PATH="$PATH:$(cygpath "$LOCALAPPDATA")/Programs/LuaJIT/bin"`, then `luajit tests/run.lua` in the
   addon folder AND in `libguildsync` when it changed. Quote the "N passed, 0 failed" line. A failure stops the release.
5. **Commit** only the release files plus the reviewed changes: `release(<addon>): X.Y.Z (<short summary>)`, trailer
   `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. Stage paths explicitly (never `git add -A`).
6. **Tag** (lightweight, prefixed): `git tag <addon>/vX.Y.Z`, then `git push origin master <addon>/vX.Y.Z`.
7. **Zip:** `python tools/pipeline/build.py <addon>` on the release commit -> `<addon>/dist/<Name>-X.Y.Z.zip`
   (reproducible; it refuses uncommitted shipped files and checks TOC/XML file lists, no dev TOC, live SavedVariables,
   embeds as real files). Then `python tools/pipeline/build.py <addon> --check` and quote its `reproducible:` line and
   sha256. Still look: one top-level `<Name>/` folder, TOC says `X.Y.Z`, no `tests/`, `features/`, `bugs/` entries.
   Never build in `dist/` from unreleased work, and never pass `--force` to replace a released zip without the
   user's request (test builds: `--allow-dirty --out <scratch>`).
8. **CurseForge:** from the repo root
   `powershell -File tools/pipeline/upload-curseforge.ps1 -Addon <addon> -DryRun`, check project, file, game version and notes,
   then the same without `-DryRun`. Report the file id it prints. Settings: `<addon>/tools/curseforge.json`
   (ProfessionShare 1809735, GuildGames 1815339; game version `1.60.1` = WoW Forever). Token: `.cursforge-token` /
   `.curseforge-token` in the repo root (gitignored) or `$env:CF_API_TOKEN`; never read, print or commit it.
   The script does not check for an existing upload: never upload the same version twice (look at the project page
   or ask). Skip this step only when the user says "no CurseForge".

## Report
Commit hash and subject, tag pushed, zip path, sha256 and the checks done, test lines, the in-game change log lines
(ProfessionShare, GuildGames), CurseForge file id (or why skipped),
and what was NOT verified (in-game behaviour unless the user confirmed it). Mention other addons with unreleased work.

## Never
- Push or tag without a release request; force-push; skip hooks.
- Put the token, real character or realm names into any committed file.
- Upload a zip built from anything but the tagged release commit.
