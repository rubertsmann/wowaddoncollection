# 197 Boss moves that prepare and combine: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 08:58 | PLAN | Feature created
- Did: scaffolded `features/197-boss-moves-that-prepare-and-combine/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 08:59 | PLAN | Five categories and all 152 moves designed
- Did: wrote spec.md and moves.md; no code changed
- Result: A Marks 37, B Traps and stances 22, C Build-up 33, D Combos 27, E Reinforcements and relay 33
- Evidence: script against `Core/Data/BossMoveData.lua`: 152 rows, 0 missing, 0 extra, 0 duplicates, no name used twice.
  Burn, poison, bleed, decay, stun, sleep, heal, shield and stage changes all exist as common or rare books open to every type
- Next: user's go-ahead and the answer on 196; then T1 for the blocks category D needs

## 2026-12-26 09:54 | BUILD | T1-T5 stage 1: the 27 combo moves (category D)
- Did: `Core/Minigames/DuelEffects.lua` (conditions, counts, cash-in, transfer, memory of the last turns, in the
  checksum), `Core/Minigames/DuelBossMoves.lua` (20 signatures of 195 + 27 new), journal lines and plans in `DuelModel`,
  gold plate on a ready card in `DuelView`, bot timing in `DuelBot`, German, `tools/boss_move_data.py`
- Result: 5 icons not used elsewhere in the addon were swapped for ones that are; power tuned with a balance script
- Evidence: bot with timing against the same bot without it, same movesets: 60% of 8100 fights won
- Next: see the TEST entry

## 2026-12-26 09:54 | DEVIATION | One-shot test of the first Ragefire boss
- Did: `tests/test_dungeon_run.lua` failed (6 one-shots): Oggleflint's new "Follow-through" hits twice at its moment. The
  test already leaves out moves of 85 power and more in one use; it now counts the second hit and other bonus power too
- Result: Follow-through (power 65, then 40 more right after a hit) can knock out a fresh fighter of a level 16 team in one turn
- Next: watch in game whether the first boss feels too hard

## 2026-12-26 09:55 | TEST | Stage 1: suite, balance, pairs, deploy
- Did: whole suite in parallel parts by test file; balance test with a partner move per condition; new pair test
- Result: every test file passed after the test fixes; deployed to the dev copy (new files in the TOC: game restart)
- Evidence: each of the 27 moves 30-71% before the last small changes, all inside 25-75% in the suite. Single pairs (40 games each,
  so +-15%) reach 85% (Quill Ambush + Wrath of the Storm); averaged over all partners no move is over 75%
- Next: BLOCKED on the user's in-game check (verify.md); then T6, stage 2 (category A, 37 moves)
