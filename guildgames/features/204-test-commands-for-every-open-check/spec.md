# 204 Test commands for every open check: spec

- Status: verifying
- Created: 2026-12-26
- Target version: next release (dev build only, nothing for players)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Every open in-game check of every GuildGames feature and bug has one `/ggd test<word> <check>` command that prepares it
and says what to look at, all in one list.

## Requirements
- R1: Every open checkbox and every NOT-VERIFIED row of a feature or bug that is verifying or in progress has a command; a missing one fails the suite.
- R2: `/ggd test<word>` lists a feature's checks; `/ggd test<word> <check>` prepares one and prints what to look at. A check with variants runs the next one each time.
- R3: `/ggd tests` lists all features, `/ggd next` runs the next open check, `/ggd ok` and `/ggd fail <note>` keep the result across a reload.
- R4: The whole list is readable outside the game in `docs/test-commands.md`, generated from the same source.
- R5: Every setup runs without an error or a refusal in the offline suite.
- R6: Checks that need something the addon cannot make (a second player, an innkeeper, a restart) say so.

## Non-goals
- Judging a result: the player looks and answers with ok or fail.
- Ticking verify.md from the game. ProfessionShare and the other addons.

## Design
- Files: `tools/test_commands.txt` (new, written by hand), `tools/test_commands.py` (new, generator and coverage check),
  `UI/TestChecks.lua` and `docs/test-commands.md` (generated), `UI/TestList.lua` (new, the commands),
  `tests/test_load.lua`, `GuildGames.toc`.
- Data shape change: results in the dev build's saved variables only. Message shape change: none.

## Tasks
- [x] T1 (M): source file, generator, coverage check. Verify: `python tools/test_commands.py --check`
- [x] T2 (M): the commands in the game. Verify: test_load "every setup of every test command runs"
- [x] T3 (M): correct checks whose text no longer fits the game. Verify: read against the code
- [x] T4 (S): docs

## Review Focus
1. RF1: a new open check without a command -> the suite fails. Pinned by: T1
2. RF2: a duel left over from the last check -> it ends before the next setup. Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged. Stored data: player data unchanged. Trust model: n/a, no peer data.
- [x] Localization: dev-only texts are plain English.
- [x] Load order: the two files load after `UI\SelfTest.lua`, whose commands they use. A new file needs a game restart.
- [x] Packaging: the files ship like the other dev files and register nothing outside the dev build.
- [x] UI layout, 3D models: n/a, chat lines only.
- [x] Tests: three tests at the end of `tests/test_load.lua`.
- [x] Docs: README, CHANGELOG, doc.md, feature-workflow skill.

## Decisions
- 2026-12-26: GuildGames only, since `/ggd` is its dev command.
- 2026-12-26: a check text comes from verify.md, so there is one source; only extra checks (letters) carry their own text.

## Open questions
- none
