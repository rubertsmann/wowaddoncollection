# 201 New Forever dungeons and boss dialogue: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 14:51 | PLAN | Feature created
- Did: scaffolded `features/201-new-forever-dungeons-and-boss-dialogue/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 14:58 | PLAN | Boss list, lines, moves and worklist written
- Did: compared QuestieDB 1.1.17 with DungeonData.lua, read fan guides for the order, wrote spec.md, worklist.md, bosses_dungeons.lua, bosses_overworld.lua, check.lua
- Result: 9 dungeons missing (67 bosses), 25 overworld bosses, 18 new legendaries planned; no addon code changed
- Evidence: `luajit check.lua balance` -> "92 bosses, 18 new moves, 167 dialogues, 346 pages, 0 problems"; win shares 42% to 65% (allowed 25 to 75); six planted errors were all reported
- Next: user answers the open questions in spec.md; then T1 and T2, or T3 first

## 2026-12-26 15:10 | TEST | Baseline suite, and three corrections to the boss data
- Did: ran the existing suite in parts; corrected the Wetlands level range (24-29) and the boss order of the Drowned City and the Shaper's Terrace to match the guides; regenerated worklist.md
- Result: every existing test passes; no addon code changed
- Evidence: all files except survivor and balance, original order, one process: "806 passed, 0 failed"; survivor and duel balance files, one process each: passed; survivor balance split by bot and seed: longest run 1383 s (limit 1800), best mean return 1.0185 (limit 1.164)
- Note: test_load.lua (5 tests) and test_options_layout.lua (1) fail when run alone (`time` is nil), they rely on an earlier test file; not part of this feature
- Next: user answers the open questions in spec.md; then T1 and T2, or T3 first

## 2026-12-26 15:17 | DECISION | User answers: rule for shipped bosses, license, overworld first
- Did: reordered the tasks (mechanism, overworld, Hall of Thanes), moved the rule for shipped bosses to 197, closed two open questions
- Result: overworld bosses are the first content; no addon code changed
- Evidence: `luajit features/201-new-forever-dungeons-and-boss-dialogue/check.lua` -> 0 problems (it now also covers shipped_skills.lua)
- Next: T1, then T2

## 2026-12-26 16:05 | BUILD | T1 and T2: assigned skills, overworld bosses
- Did: new Core/Data/BossSkillData.lua (134 dungeon and 25 overworld bosses), `DuelAbilities.BossSkill` and its callers, lines of 25 overworld bosses in NpcDialogueData.lua, tests/test_boss_skill.lua
- Result: every boss has exactly one of own move and assigned skill. Scarlet Executioner (1841) is a rare elite and does not lead its own team, so its assigned skill is not used
- Evidence: whole suite: "960 passed, 0 failed"
- Next: T3: the facts of the 9 new dungeons

## 2026-12-26 18:56 | BUILD | T3 recorder
- Did: `/ggd dungeon record [on|off|list|clear]` in `UI/DungeonDev.lua` keeps every creature seen per instance in the saved data; test in `tests/test_dungeons.lua`
- Result: the facts for the nine dungeons can be collected in the game
- Evidence: test_dungeons: 4 passed, 0 failed
- Next: BLOCKED: T4 to T12 need the npc ids, levels and boss order from the live game (the user walks through a dungeon with the recorder on, then `/reload`) and the user's yes to each boss list

## 2026-12-26 18:56 | NOTE | earlier deploy, logged late
- Did: `python tools/pipeline/deploy.py guildgames` ran between 16:07 and 16:08 on 2026-12-26
- Result: the dev copy had the state of that time; newer code needs a new deploy
- Evidence: "GuildGames-Dev: 137 files, 36 written, 0 removed"
- Next: deploy again after the test commands are in; restart the game (new files)

## 2026-12-26 19:58 | DEVIATION | the nine dungeons in a hand-kept file, for the dev build first
- Did: `Core/Data/ForeverDungeonData.lua` (67 bosses, 18 new moves, lines) instead of new entries in the generated data; `checked = false` per dungeon; `dev.only` in `tools/pipeline.json` with `wowpipe.live_files`; `tools/forever_dungeons.py`. The earlier BLOCKED entry no longer holds: the client's creature cache had the facts of 61 bosses. All nine built at once after the user's goal, planned order taken as S2
- Result: dev build has 28 dungeons; the release zip has neither the file nor its TOC line. 6 bosses are stand-ins, 1 (Min'loth) comes from a second record of the same name
- Evidence: forever_dungeons.py: "67 bosses, 7 not cached yet, 6 with open points"; scratch zip of 140 files without the file; pipeline tests: Ran 21 tests, OK
- Next: balance

## 2026-12-26 19:58 | TEST | balance, suite, test commands, deploy
- Did: Archive Lockdown power 65 -> 50 (won 78%, now 68%), Spirit Unbound 75 -> 85 (24% in the suite's measure, now inside the limits); 21 checks `/ggd testforever 1` to `21`; opener `dungeons` in `UI/TestList.lua`; deployed
- Result: green after the fix of one test command
- Evidence: whole suite 993 passed, 1 failed (test command with an unknown step); after the fix test_load 42 passed, 0 failed; test_forever_dungeons 9 passed; test_commands: 344 checks, 81 groups, 0 problems; "GuildGames-Dev: 141 files, 2 written, 0 removed"
- Next: user: restart the game, `/ggd testforever 2` to `11` and `21` anywhere, `12` to `20` inside each dungeon; then replace stand-ins, set `checked = true`

## 2026-12-26 22:31 | DECISION | all nine dungeons ship unchecked in 1.24.0
- Did: gate and `dev.only` entry removed on the user's decision, stand-ins included; tests that assumed 19 dungeons tell the two groups apart; cases for the 7 new pay-off moves; book shop pick fixed (`BookShop.Offers`)
- Result: no in-game check had run before: the saved data held no result of `/ggd testforever` and no `dungeonRecord`
- Evidence: 94 files 994 passed, 0 failed; duel balance 4 passed, survivor balance 1 passed; test_commands: 349 checks, 82 groups, 0 problems; pipeline tests: Ran 21 tests, OK
- Next: user: `/ggd testforever 3` to `11` anywhere, `12` to `20` inside each dungeon, then `/reload`; then replace stand-ins, correct order and levels, set `checked = true`

## 2026-12-26 22:42 | NOTE | 1.24.0 released
- Did: commit 15dccdd, tag guildgames/v1.24.0, CurseForge file 10634288; dev copy deployed
- Result: the nine dungeons are in the release zip, still unchecked in the game
- Evidence: "reproducible: ... GuildGames-1.24.0.zip matches a fresh build (141 files, sha256 939a6574...)"; "GuildGames-Dev: 141 files, 6 written, 0 removed"
- Next: user: restart the game, `/ggd testforever 3` to `20`, then `/reload`; then replace stand-ins, correct order and levels, set `checked = true`

## 2026-12-26 23:48 | BUILD | T14 teams for the nine dungeons, T15 Onyxia's Lair
- Did: `trash` lists (111 creatures) and Onyxia (npc 10184, 4 dragonkin, move Deep Breath, two dialogues) in `Core/Data/ForeverDungeonData.lua`; her row left `Dungeons.RAIDS`; German texts; tests, `tools/forever_dungeons.py` and checks 22 to 24
- Result: every boss of the nine dungeons leads a team of 6, Onyxia one of 5. 105 of the 111 creatures and one of Onyxia's four have a stand-in model; the stand-ins' ranks and types are guesses too. Nothing seen in the game
- Evidence: all 96 test files pass (test_boss_skill failed twice on "two own moves per dungeon", adjusted: 5 passed, 0 failed); duel balance at full size, split into 24 parts: 24 PASS; Deep Breath wins 49% against the legendaries; test_commands: 352 checks, 82 groups, 0 problems; forever_dungeons.py: "183 creatures, 116 not cached yet, 112 with open points"
- Next: deploy the dev copy, then the user: `/reload`, `/ggd testforever 22` to `24`

## 2026-12-26 23:52 | NOTE | dev copy deployed
- Did: `python tools/pipeline/deploy.py guildgames`; not committed, not released
- Result: teams and Onyxia's Lair are in the dev copy; `/reload` is enough
- Evidence: "GuildGames-Dev: 141 files, 5 written, 0 removed"
- Next: user: `/reload`, `/ggd testforever 22` to `24`; then decide on the release

## 2026-12-26 23:54 | BUILD | real facts for 11 creatures of The Shaper's Terrace
- Did: type and model from the client cache for ten team creatures and Tor'Rel in `Core/Data/ForeverDungeonData.lua`, `guess` dropped
- Result: 95 of the 111 team creatures, one of Onyxia's four and five bosses are still stand-ins
- Evidence: `tools/forever_dungeons.py` prints "ok" for them
- Next: release 1.25.0

## 2026-12-27 00:01 | TEST | release 1.25.0
- Did: version, notes and in-game change log for 1.25.0; tests, full balance, dev copy
- Result: all test files pass; nothing checked in the game
- Evidence: 96 test files, test_load once red on the outdated generated check list, then "43 passed, 0 failed"; full duel balance 20 of 20 parts PASS; libguildsync "60 passed, 0 failed"
- Next: user: `/ggd testforever 22` to `24`; replace the remaining stand-ins from the client cache

## 2026-12-27 00:10 | NOTE | released as 1.25.0
- Did: commit 2e217e7, tag `guildgames/v1.25.0`, zip built and uploaded to CurseForge
- Result: CurseForge file id 10636933, in review there
- Evidence: `build.py --check` "reproducible", sha256 f3d4fe10352f3fc76d63d2c3d228bb81404aadadecb53586ff2dfc1ac6c60836
- Next: user: `/ggd testforever 22` to `24`; replace the remaining stand-ins from the client cache

## 2026-12-27 19:42 | BUILD | T16 Hyjal Summit
- Did: `Core/Data/ForeverDungeonData.lua` entry `hyjalsummit` (instance 2981): 13 bosses, 34 dialogues, 21 kinds of trash for the
  teams, own moves Unstable Dream and Dreamfall (EN + DE); tests, README, CHANGELOG, checks 25 and 26; dev copy deployed
- Result: open in the browser, recognised inside, 13 different full teams. Not committed, not released, not checked in the game
- Evidence: 96 test files, "1001 passed", 0 failed; full duel balance 20 of 20 parts PASS (Unstable Dream 57%, Dreamfall 66%).
  First run was red: Dreamfall won 76% in the small sample and its description was too long; power 75 -> 65, healing 30% -> 25%.
  Client cache: 12 of 13 bosses "ok"; Elder Sendariel and all 21 trash creatures "not cached yet"
- Next: user: `/reload`, `/ggd testforever 25` anywhere, `26` inside; close the game after the visit, then replace the stand-ins

## 2026-12-27 20:01 | TEST | release 1.26.0
- Did: version, notes and in-game change log for 1.26.0; tests, full balance, dev copy
- Result: all tests pass; the user confirmed the bubble inside Hyjal Summit on the dev copy. Fights, boss order and models not checked
- Evidence: 95 test files "1000 passed", 0 failed; test_survivor_balance in 5 parts PASS; full duel balance 10 of 10 parts PASS; libguildsync "60 passed, 0 failed"
- Next: user: `/ggd testforever 25` and `26`; replace the stand-ins from the client cache after a visit

## 2026-12-27 20:10 | DOC | 1.26.0 released
- Did: commit 7deb96c, tag guildgames/v1.26.0 pushed, zip built and uploaded to CurseForge
- Result: released; CurseForge reviews the file before it is public
- Evidence: "reproducible: ... GuildGames-1.26.0.zip matches a fresh build (141 files, sha256 01291bdb...)"; "uploaded: file id 10658444"
- Next: user: `/ggd testforever 25` and `26`; visit the raid, close the game, then replace the 21 stand-in models
