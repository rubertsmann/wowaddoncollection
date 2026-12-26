# 118 Ability books from dungeon boss abilities: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 16:43 | PLAN | Feature created
- Did: scaffolded `features/118-ability-books-from-dungeon-boss-abilities/` from the templates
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

## 2026-12-11 17:05 | BUILD | T1 boss move proposals; legendary books and flavor text decided
- Did: (user: "what about creating new abilities from the boss data"; mid-turn: "the abilities should also be
  available as legendary books", "with flavor text where they came from") `tools/boss_moves.py` (new, dev): Classic
  dungeon bosses from the encounter database (original rows, else the Classic table), their original-version
  abilities only (later-expansion sections and pages left out), keyword mapping onto the existing effect vocabulary
  and an element, the ability that maps best and is not taken by another boss, learners = creature type, rarity
  legendary, `last` = the dungeon's last encounter, flavor "Learned from <boss> in <dungeon>.". Fixes on the way:
  word boundaries ("Justice" was frost through "ice"), apostrophes in ids, slumber/vines as nature. Spec: R3
  (legendary, shop legendary slot), R6 (flavor), design, review focus, decisions, open questions.
- Result: 161 bosses, 151 proposals, 10 need a hand pick; 16 proposals are a plain hit; 10 ability names still
  repeat (Sleep, Renew, War Stomp, Cleave, ...). The mapping is a first draft: e.g. Taragaman gets "Uppercut" (hit
  only), Chain Heal maps a bleed. `last` follows the wiki's encounter order, not yet the reviewed order (114 T1).
- Evidence: `python -I tools/boss_moves.py ...` -> `161 bosses, 151 with a proposed move, 10 need a hand pick`;
  `evidence/selection.md`
- Next: T2 review with the user, dungeon by dungeon (start: Ragefire Chasm, Blackrock Spire); settle the legendary
  shop slot question; rerun after 114's `--roster` pass (levels, missing npc ids).

## 2026-12-11 17:16 | DECISION | split further (user: "check again if the features can be split even more")
- Did: moved parts into new features: 114 -> 119 (shipped boss data: boss list, generator, guard, SetCreature
  probe); 115 -> 120 (boss ring); 116 -> 121 (boss dialogue); 118 -> 122 (books: drop, shop slot, flavor). The
  shop doubling is 123. spec.md trimmed (goal, requirements, design, tasks, decisions); INDEX titles updated. The
  user: after this split the features stay as they are.
- Result: this spec covers only its own part; the moved requirements live in the new feature.
- Evidence: features/INDEX.md rows 114-123
- Next: as before for the remaining part (see spec.md tasks).

## 2026-12-11 19:39 | BUILD | T2 + T3 boss moves in the catalog
- Did: (user's goal: implement every remaining feature without stopping) `tools/boss_move_data.py` (new) ->
  `Core/Data/BossMoveData.lua` (172 moves; kinds: blight 29, bulwark 10, curse 8, dominion 1, doom 3, drain 8,
  flurry 12, fury 4, hammer 37, hush 7, rally 2, renewal 18, slumber 12, smash 5, sunder 6, terror 2, warcry 8);
  short-name overrides for 13 bosses. `BOSS_KINDS`, `bossMove`, `BossMove`, `unspecified` = type 10,
  OfRarity/LearnableBy without boss moves (Core/Minigames/DuelAbilities.lua). The dungeon boss uses its own move
  (Core/Minigames/DungeonRun.lua). Dev `/ggd caught setup` leaves boss books out; `/ggd dungeon moves|book`
  (UI/DungeonDev.lua). tools/duel_abilities_doc.lua loads the boss data, `--boss` prints their table. 40 DE keys.
  Tests: catalog (boss test; the 100 counted without boss moves), balance (boss kinds), dungeon run (a multi-hit
  move counts all its hits as one heavy move), load (setup), dungeons (dev commands).
- Result: offline suite green. Balance per kind against the legendaries: 33-65% after tuning bulwark (16% -> 63%),
  flurry (75% -> 65%), blight (68% -> 63%).
- Evidence: `luajit tests/run.lua` -> 639 passed, 0 failed; `GG_TEST=duel_balance DUEL_BALANCE=full` report
- Next: 122 (book drop on the first win, shop slot 8, flavor text).

## 2026-12-11 19:39 | DEVIATION | dungeon boss boost 5 -> 3
- Did: the boss now carries its own legendary move; with +5 the trained team won 7 of 60 (1.8.0: 13 of 60). Boost 4:
  8 of 60; boost 3: 11 of 60. `DungeonRun.BOSS_BOOST` and `NpcDuels.BOOST.dungeon` = 3.
- Result: about the difficulty the user tested in 1.8.0; 116's decision "+5" (user) changed, noted there.
- Evidence: tests/test_dungeon_run.lua balance test (11 of 60)
- Next: the user judges the difficulty in the final test run.

## 2026-12-26 19:12 | NOTE | open checks reworded
- Did: verify.md: boss moves of Ragefire Chasm as they are now.
- Result: the checks fit the current game again; nothing was checked in the game.
- Evidence: tools/test_commands.txt has a setup for each
- Next: the open checks in the game (docs/test-commands.md)
