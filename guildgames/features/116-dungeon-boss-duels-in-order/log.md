# 116 Dungeon boss duels in order: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 16:43 | PLAN | Feature created
- Did: scaffolded `features/116-dungeon-boss-duels-in-order/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 16:45 | PLAN | spec written (split from 114)
- Did: wrote spec.md from the user's description of the dungeon experience (114 log, 16:45 DECISION): goal,
  requirements, design, tasks, review focus, decisions, open questions.
- Result: planned; depends on 114's shipped data (`Core/Data/DungeonData.lua`, not built yet).
- Evidence: spec.md
- Next: the user answers this spec's open questions; build after 114 T4b.

## 2026-12-11 16:47 | DECISION | user answered the open questions
- Did: recorded the answers in spec.md (requirements and Decisions): 116 boss +5 / team +2, progress never resets;
  117 the first win always catches; 118 one book per boss, dropped on the first win.
- Result: no open user question left in this spec.
- Evidence: spec.md Decisions 2026-12-11 (user)
- Next: build after 114 T4b (shipped dungeon data).

## 2026-12-11 17:16 | DECISION | split further (user: "check again if the features can be split even more")
- Did: moved parts into new features: 114 -> 119 (shipped boss data: boss list, generator, guard, SetCreature
  probe); 115 -> 120 (boss ring); 116 -> 121 (boss dialogue); 118 -> 122 (books: drop, shop slot, flavor). The
  shop doubling is 123. spec.md trimmed (goal, requirements, design, tasks, decisions); INDEX titles updated. The
  user: after this split the features stay as they are.
- Result: this spec covers only its own part; the moved requirements live in the new feature.
- Evidence: features/INDEX.md rows 114-123
- Next: as before for the remaining part (see spec.md tasks).

## 2026-12-11 19:00 | BUILD | T1, T3, T4: boss duels in order
- Did: `Core/Minigames/DungeonRun.lua` (new: Progress, Next, Refusal, Team, Finish, NoteTeam, SanitizePersisted; TOCs and
  tests/run.lua); `Core/Minigames/NpcDuels.lua` tier "dungeon", BOOST.dungeon, IsBoss, Team hand-off;
  `Core/Minigames/AzeCaught.lua` sanitize hook; `UI/DungeonDialogue.lua` Fight -> Duels.StartNpc (stand-in line gone);
  `UI/NpcDuelButton.lua` FinishDungeon at the duel's end; `UI/DungeonRing.lua` progress from DungeonRun; 4 chat lines
  EN/DE; `tests/test_dungeon_run.lua` (6); README, CHANGELOG.
- Result: offline green; deployed. Balance: as a world boss lead a trained team won 2/60, at the boss's own rank 13/60
  (DEVIATION in Decisions); elite NPCs of level 16 lose 60/60 (they field 2).
- Evidence: `luajit tests/run.lua` -> 632 passed, 0 failed; deploy "GuildGames-Dev: 116 files, 9 written, 0 removed"
- Next: user: game restart, verify.md in-game checklist 1-4; say whether the difficulty feels right.

## 2026-12-11 19:07 | VERIFY | boss duel won in game
- Did: added the dev command `/ggd duel win` (UI/DuelDev.lua: the other side forfeits the running fight); the user
  fought a dungeon boss and won with it.
- Result: checklist 1-2 pass; 3 (a loss) and 4 (refusals) not reported.
- Evidence: user report 2026-12-11: "works as expected"
- Next: released in GuildGames 1.8.0; user: checklist 3-4, then done.

## 2026-12-11 19:39 | DEVIATION | boss boost 5 -> 3 (from 118)
- Did: 118 gives every dungeon boss its own legendary move; to keep the difficulty tested in 1.8.0, the boss boost
  is now 3 (`DungeonRun.BOSS_BOOST`, `NpcDuels.BOOST.dungeon`). Changes the decision "boss +5" (user, 2026-12-11).
- Result: a trained team wins 11 of 60 against Oggleflint (1.8.0: 13 of 60).
- Evidence: tests/test_dungeon_run.lua balance test
- Next: in-game checklist 3-4; the user judges the difficulty in the final test run.
