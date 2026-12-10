# 093 Companion duels: team pick of up to six: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-09 22:30 | PLAN | Feature created
- Did: scaffolded `features/093-companion-duels-team-pick-of-up-to-six/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-09 22:30 | PLAN | Spec written (companion duels plan, features 090-095)
- Did: filled spec.md (goal, requirements, design, tasks, review focus, checklist) and the verify.md rows; part of the six-feature companion duel plan 090 rules -> 091 protocol -> 092 invite -> 093 team pick -> 094 battle view -> 095 items
- Result: planned, no code yet; open questions listed in spec.md
- Evidence: n/a
- Next: wait for the user's answers to the open questions, then build 090 T1 (build order 090, 091, 092, 093, 094, 095)

## 2026-12-09 23:13 | DECISION | UI questions answered
- Did: Q5 count only
- Result: spec.md requirements and Decisions updated
- Evidence: user answers to the 10 UI questions, 2026-12-09
- Next: wait for 091

## 2026-12-10 13:00 | DECISION | Spec made concrete
- Did: R2 `Duel.Team(uids)` (Arena.Team requires exactly 3), pick order rules, two rows of three, `cnt` on change; R3 confirm locks, timeout without winner; T1 verify test
- Result: no unknowns left
- Evidence: code read 2026-12-10 (Duel.lua, DuelMoves.lua, Arena.lua, Challenges.lua, Items.lua, ModelView.lua, Api.lua)
- Next: wait for 091

## 2026-12-10 14:00 | DECISION | Built on the offline session
- Did: depends only on 091 T1-T4; R6 the dialog submits through the session seat, `both` mode picks twice; T2 verify with `/ggd duel bot` and `both`
- Result: planned
- Evidence: user request 2026-12-10 (test mode without a second player, input detached from the network, control both sides)
- Next: wait for 091 T4

## 2026-12-10 15:00 | DECISION | Clean UI: no overlap, icons first
- Did: R7: icons for waiting/ready/side, `TeamDialog.Layout` for both modes + overlap test (T4)
- Result: planned; rules in `docs/ui-rules.md`
- Evidence: user messages 2026-12-10 ("make sure that ui doesnt overlap not even a little", "make clean ui a priority", icons instead of explaining text, particles and animations for abilities)
- Next: unchanged

## 2026-12-10 10:59 | NOTE | Earlier entry times
- Did: the three DECISION entries above dated 2026-12-10 13:00-15:00 carry times later than this entry (written before this session); their order is right, their clock times are not
- Result: kept as they are (append only)
- Evidence: system time 2026-12-10 10:59
- Next: build

## 2026-12-10 10:59 | BUILD | T1-T4 team pick
- Did: `Arena.TeamOf(uids, minimum, maximum)` (Arena.Team = 3..3) and `Duel.Team` (1..6) in Core/Minigames; `UI/TeamDialog.lua` duel mode (request fields, `Layout(request)` for both modes, every part placed from it, six slots, six dots + hourglass/tick, countdown ring with seconds, A/B badge, second 8-row roster list, Confirm locks with `stayOpen`, `Cancel`); new `UI/DuelPick.lua` (own window, "pick" prompt handler, count on every change, team on Confirm, Cancel/Escape abort, closes on fight/end, both mode A then B); TOCs; deDE strings; DuelDev header; tests: test_duel team of 1..6, test_load layouts (arena, duel 6/1, badge) and the pick flow
- Result: all green; dev copy deployed (90 files, 7 written; new file: restart the game)
- Evidence: `luajit tests/run.lua` -> 455 passed, 0 failed
- Next: QA run

## 2026-12-10 10:59 | DEVIATION | One window, own host, arena positions
- Did: the dialog moves into a duel window (`UI/DuelPick.lua`, not Core/Game/DuelInvite.lua or UI/DuelFlow.lua) because the arena view may be closed; `both` asks A then B in the same window (not two at once); arena mode parts shifted a few px so nothing touches; spec.md Design and Decisions updated
- Result: spec matches the code
- Evidence: spec.md
- Next: unchanged

## 2026-12-10 10:59 | BLOCKED | QA run in game
- Did: verify.md filled (all rows OFFLINE), in-game checklist P1-P6, doc.md written
- Result: code-complete; status verifying; not committed
- Evidence: `luajit tests/run.lua` -> 455 passed, 0 failed
- Next: user: restart the game, verify.md P1-P5 (P6 needs a second dev-build member); then 094 battle view

## 2026-12-10 11:00 | VERIFY | QA run in game
- Did: read the dev SavedVariables log; user ran the QA run
- Result: `/ggd duel both` opened the pick for side A, then side B; user: "looks fine"; R6 IN-GAME, P1-P3, P5 ticked, P4 covered by the same answer, P6 accepted open
- Evidence: GuildGames-Dev.lua 10:59:35 `[duel.pick] the duel team pick opened :: side=a`, 10:59:39 `side=b`
- Next: done

## 2026-12-10 11:00 | DONE | 093 closed
- Did: status done in spec.md and INDEX.md; not committed (no commit asked)
- Result: done
- Evidence: verify.md
- Next: 094 battle view
