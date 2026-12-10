# 090 Companion duels: rules engine and modular moves: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-09 22:30 | PLAN | Feature created
- Did: scaffolded `features/090-companion-duels-rules-engine-and-modular-moves/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-09 22:30 | PLAN | Spec written (companion duels plan, features 090-095)
- Did: filled spec.md (goal, requirements, design, tasks, review focus, checklist) and the verify.md rows; part of the six-feature companion duel plan 090 rules -> 091 protocol -> 092 invite -> 093 team pick -> 094 battle view -> 095 items
- Result: planned, no code yet; open questions listed in spec.md
- Evidence: n/a
- Next: wait for the user's answers to the open questions, then build 090 T1 (build order 090, 091, 092, 093, 094, 095)

## 2026-12-09 22:45 | DECISION | Open questions answered
- Did: recorded the user's answer in spec.md Decisions: : user: a duel costs and pays nothing (no AzeCoin, XP, needs or hearts).
- Result: no open questions left
- Evidence: user message 2026-12-09
- Next: build 090 T1

## 2026-12-09 22:50 | TEST | Baseline
- Did: ran the suite before any code
- Result: baseline green
- Evidence: `luajit tests/run.lua` -> 398 passed, 0 failed
- Next: T1-T6 engine and registry

## 2026-12-09 23:10 | BUILD | T1-T6 engine, registry, base moves, tests
- Did: new `Core/Minigames/DuelMoves.lua` (registry, context helpers Damage/Boost/Block/Heal/Revive/Event/Random, moves attack/block/guard/focus), new `Core/Minigames/Duel.lua` (New, Apply, Refusal, Random, Checksum, Active, turn limit, faint/replace, forfeit); both TOCs and `tests/run.lua` PURE_FILES after Arena.lua; deDE keys; new `tests/test_duel.lua` (17 tests)
- Result: all green; balance 4.27 hits per faint (target 3-5)
- Evidence: `luajit tests/run.lua` -> 415 passed, 0 failed; `DUEL_BALANCE=1` -> hits per faint 4.2727272727273
- Next: T7 skill

## 2026-12-09 23:20 | BUILD | T7 skill guildgames-new-move + dry run
- Did: wrote `.claude/skills/guildgames-new-move/SKILL.md`; dry run: added a move `bite` (power 55, own defense -1, not twice) and a type-1 moveset following only the skill, ran the suite, restored the three files from a scratch copy
- Result: first dry run failed 5 base tests because the test fixture used creature type 1; fixture changed to type 0 (default moveset) and the skill notes it; second dry run green
- Evidence: dry run 1 -> 411 passed, 5 failed; dry run 2 -> 416 passed, 0 failed; after revert -> 415 passed, 0 failed
- Next: T8

## 2026-12-09 23:25 | DEVIATION | README/CHANGELOG lines moved to 094
- Did: T8 done for the locale keys; the README section and CHANGELOG line wait for 094 (the engine alone is not playable), spec.md updated
- Result: all tasks ticked, every verify row OFFLINE; status verifying (icon check in game with 094; not committed)
- Evidence: verify.md
- Next: start 091 T1 (protocol 2.3 decision + protocol.md draft)

## 2026-12-09 23:14 | NOTE | Correction: entry times
- Did: the entries "Baseline" (22:50), "T1-T6" (23:10), "T7 skill" (23:20) and "DEVIATION" (23:25) carry estimated times, not the system clock; their order is right, all happened between 22:45 and 23:05 (system clock 23:13 at the next decision)
- Result: times corrected here, old entries left as written
- Evidence: `date` -> 2026-12-09 23:13
- Next: unchanged: start 091 T1 once the user confirms

## 2026-12-10 00:21 | NOTE | Movesets will come from the companion
- Did: noted from 096/097: a companion will have exactly 4 moves (start: the base moves); `Duel.Moveset`/`DuelMoves.MovesetFor` then reads the companion's `mv` instead of the creature type
- Result: no change to 090 now; 096 T7 does it
- Evidence: 096 spec R6
- Next: unchanged (091 T1 once the user confirms)

## 2026-12-10 11:39 | DONE | 090 closed with 094's QA run
- Did: the last open check (the move icons in the battle view) was part of 094's QA run
- Result: user: "works fine - confirm everything works"; status done; not committed
- Evidence: 094 verify.md; GuildGames-Dev.lua 11:32 `[caught.duel]` lines (Angriff used in a full duel)
- Next: none
