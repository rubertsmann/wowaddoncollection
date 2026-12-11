# 124 Dungeon browser: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 23:34 | PLAN | Feature created
- Did: scaffolded `features/124-dungeon-browser/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 23:36 | PLAN | spec written
- Did: filled `spec.md` (R1-R7, T1-T6, RF1-RF5); read 119 (raids left as an unanswered open question), 120 ring, DungeonRun storage.
- Result: plan ready; three open questions (raids, wrap vs bounded canvas, entry point).
- Evidence: `features/124-dungeon-browser/spec.md`
- Next: user answers Q1-Q3, then T1 (`DungeonBrowserEntries`, tests first).

## 2026-12-11 23:40 | DECISION | raids, canvas, entry point
- Did: recorded the user's answers in `spec.md` Decisions; R1, R2, T2, T5, RF2 rewritten.
- Result: raids stay locked rings, raid support is a separate feature 125; bounded canvas panned like the world map; opened from a "Dungeons" tab next to "Duels" as a full-screen view.
- Evidence: user answers 2026-12-11
- Next: T1 (`DungeonBrowserEntries`, `DungeonRun.Caught`, tests first) when the user says to build.

## 2026-12-11 23:48 | DECISION | one icon per dungeon, one ring at a time
- Did: R2 split into R2 (icon map) and R2a (click opens that dungeon's ring, another click switches); R3, R4, R6, R7, Design, T2, T4, RF1, RF6 rewritten; zoom dropped.
- Result: the map draws only icons; 3D portraits only for the one open ring from a pool of 19.
- Evidence: user request 2026-12-11
- Next: T1 (`DungeonBrowserEntries`, `DungeonRun.Caught`, tests first) when the user says to build.

## 2026-12-11 23:55 | NOTE | prod creature data has no raid creatures
- Did: read the live `GuildGames.lua` SavedVariables (copied to the session scratchpad), matched `db.creatures.collected` (280, from 2 members) and `learned` (86) against the raid rosters in 114's `roster.json` (MC 55, BWL 39, ZG 66, AQ20 36, AQ40 52, Naxx 98 enemies; Onyxia 0).
- Result: 0 raid creatures in the prod data (12 dungeon enemies); raids stay locked as decided. The Wowhead roster already has raid enemies with display ids, which a later raid feature can use.
- Evidence: scratchpad `raidcheck.lua` output `learned 86 collected 280`, per raid `in prod 0`
- Next: T1.

## 2026-12-12 00:05 | BUILD | T1-T5 dungeon browser built
- Did: `Core/Minigames/Dungeons.lua` (`List`, `RAIDS`, `CONFIRMED`), `Core/Minigames/DungeonRun.lua` (`Caught`), `Core/View/Model.lua` (browser entries/layout/pan/focus/start/covered/tooltips; `DungeonRingBossLines` browse wording), `UI/DungeonRing.lua` (ring body split: `NewBody`/`ShowBody`/`StopBody`, portraits pooled per size), `UI/DungeonBrowser.lua` (new), `UI/AzeCaughtPanel.lua` (dungeon button after Duels, tabs 86 px), `Locales/deDE.lua`, `GuildGames.toc`, `tests/test_dungeon_browser.lua` (9 tests).
- Result: offline suite green; dev copy deployed (TOC changed: game restart needed).
- Evidence: `luajit tests/run.lua` -> `646 passed, 0 failed`; `deploy.py guildgames` -> `GuildGames-Dev: 119 files, 2 written, 0 removed`
- Next: see the DEVIATION entry below.

## 2026-12-12 00:06 | DEVIATION | Escape, combat, ring mouse, portrait pools
- Did: spec R1, R2a, R3, R6, Design, RF5 and Decisions updated: Escape closes the browser at once; not in combat; the open ring takes no mouse but its portraits, icons under its disc hide, a disc click keeps it; portraits pooled per size (<= 39).
- Result: spec describes the build.
- Evidence: `spec.md` Decisions 2026-12-12
- Next: T6 docs.

## 2026-12-12 00:08 | DOC | README, CHANGELOG, doc.md, verify.md
- Did: README (Dungeon browser), CHANGELOG (Unreleased), `doc.md`, `verify.md` (OFFLINE rows, in-game checklist steps 1-6); INDEX status verifying.
- Result: feature is verifying; the look, drag feel and frame rate are in-game checks.
- Evidence: `features/124-dungeon-browser/verify.md`
- Next: the user restarts the game (TOC changed) and runs the in-game checklist in `verify.md`; then commit on request.

## 2026-12-12 00:09 | DONE | in-game QA run passed
- Did: user ran the dungeon browser in game; verify.md RF5 -> IN-GAME, checklist ticked, look/feel notes added; status done in spec, doc, INDEX.
- Result: every row OFFLINE or IN-GAME; feature done, not committed or released yet.
- Evidence: user report: "works perfectly fine ingame"
- Next: commit and release on the user's request (commit hash into INDEX.md); a raid feature later with a new id.
