# 195 Boss signature moves: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 01:41 | PLAN | Feature created
- Did: scaffolded `features/195-boss-signature-moves/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 01:41 | PLAN | spec with a Scarlet Monastery pilot
- Did: checked the 118 moves against their wiki abilities; wrote spec.md (goal, requirements, design, pilot table).
- Result: planned; no code changed. 118's keyword mapping misfits many bosses, 28 have no source ability.
- Evidence: baseline `luajit tests/run.lua` -> 882 passed, 0 failed
- Next: the user confirms the pilot table, then T1.

## 2026-12-26 08:50 | DECISION | 20 bosses instead of 172
- Did: the user narrowed the scope to 20 memorable bosses and accepted the list.
- Result: spec.md rewritten; the Scarlet pilot is part of the 20 (Herod, Whitemane).
- Evidence: spec.md Decisions
- Next: build.

## 2026-12-26 08:50 | BUILD | moves, revive, spin, mapping overrides; deployed
- Did: `BOSS_SIGNATURES`, `revive`, `show` (DuelAbilities), `side.revived` (Duel), `spin` (DuelModel, DuelView),
  `SIGNATURES`/`OVERRIDES` (tools/boss_move_data.py), DE, tests/test_boss_signatures.lua.
- Result: signature win shares 38-70%. test_load and test_options_layout fail when run alone (global `time` comes from
  an earlier test file); they pass in a shared run.
- Evidence: 887 passed, 0 failed (2 + 760 + 125); `GuildGames-Dev: 125 files, 6 written, 0 removed`
- Next: the user's in-game check (verify.md); then 196.

## 2026-12-26 19:12 | NOTE | open checks reworded
- Did: verify.md: boss books as they are now.
- Result: the checks fit the current game again; nothing was checked in the game.
- Evidence: tools/test_commands.txt has a setup for each
- Next: the open checks in the game (docs/test-commands.md)
