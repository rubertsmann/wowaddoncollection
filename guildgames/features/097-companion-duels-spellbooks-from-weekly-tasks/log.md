# 097 Companion duels: spellbooks from weekly tasks: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-09 23:31 | PLAN | Feature created
- Did: scaffolded `features/097-companion-duels-spellbooks-from-weekly-tasks/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-10 00:20 | PLAN | Questions answered, spec written
- Did: asked the user 5 questions, recorded the answers under Decisions, filled spec.md and verify.md
- Result: planned
- Evidence: user answers 2026-12-09
- Next: wait for 096 T6/T7 (catalog in code, 4-move loadout); 097: answer the open question on book tasks and rank bonus

## 2026-12-10 12:00 | DECISION | Type-bound abilities (096 R9)
- Did: replaced "any companion can learn any ability": Teach refuses a type that is not in the ability's `learners` (refusal `type`), the dialog greys those companions, the tooltip names the types; RF5 for books without a fitting companion
- Result: planned
- Evidence: 096 log 2026-12-10
- Next: wait for 096 T6/T7; answer the open question on book tasks and rank bonus

## 2026-12-10 00:37 | DECISION | Menu placement answered
- Did: recorded the user's placement answers; menus drawn in `097-companion-duels-spellbooks-from-weekly-tasks/evidence/ui-walkthrough.md`
- Result: spec.md requirements and Decisions updated
- Evidence: user answers 2026-12-10
- Next: unchanged (097: open question on book tasks and rank bonus; 098: wait for 097)

## 2026-12-10 13:00 | DECISION | Open question closed
- Did: R2: 6 named goal tasks carry books (3 common, 2 rare, 1 epic), pick formula, paid with the goal reward under one mark; ranks +50% (90/60/40, 225/150/90); target 1.6.0
- Result: no open questions; user may veto the book list or the +50%
- Evidence: code read 2026-12-10 (Duel.lua, DuelMoves.lua, Arena.lua, Challenges.lua, Items.lua, ModelView.lua, Api.lua)
- Next: wait for 096 T6/T7

## 2026-12-10 15:00 | DECISION | Clean UI: no overlap, icons first
- Did: R8: icon cards, type icons instead of "Only:", compare arrows, layouts + overlap test (T7), learn animation
- Result: planned; rules in `docs/ui-rules.md`
- Evidence: user messages 2026-12-10 ("make sure that ui doesnt overlap not even a little", "make clean ui a priority", icons instead of explaining text, particles and animations for abilities)
- Next: unchanged

## 2026-12-10 16:00 | DECISION | Model views normalized first
- Did: spec points at 094 T0 (shared `actor` preset, `ModelView.FACING`, an area on every view, portrait fallback icon, `PetView.Portrait`); 3D models line in the checklist
- Result: planned
- Evidence: review of the ModelView callers 2026-12-10 (pad/facing/area/fallback set per file; round portrait built by hand in TeamDialog and PetView)
- Next: 094 T0 before any duel view

## 2026-12-10 15:22 | BUILD | T1 teach, T2 book items, T3 book rewards
- Did: `DuelAbilities.TeachRefusal/Teach/OfRarity/TypeOf/HasDamage`, optional `retired` on abilities, `TYPE_TEXTS`, `RARITIES[].bookPrice` (098 prices); `Items.RegisterBook` (called by DuelAbilities per ability: group `spellbooks`, kind `spellbook`, `unlisted`), `Items.BookID`, `Items.Give`, EFFECTS.spellbook (context `teach = {uid, slot}`, `busy`), BuyRefusal "unlisted"; Challenges `book` on 6 goal tasks, `BookFor`, payGoal gives the book, BEST 90/60/40, RUN 225/150/90; ShopView: books not in the Shop list, no Use button, rarity colour, tooltip with stats/learners/retired; `Model.DuelMoveStats`, `Model.DuelLearnersText` (DuelView.MoveStatsText now calls it); new tests/test_spellbooks.lua, 2 tests in test_challenges
- Result: offline green
- Evidence: `luajit tests/run.lua` -> 505 passed, 0 failed
- Next: T4/T7 Abilities view + layout, T5 teach dialog

## 2026-12-10 15:22 | DEVIATION | Creature type names and the example id
- Did: type names for "Only: ..." come from our own Text keys (Beast, Dragonkin, ...; deDE) instead of client strings: the client gives no id -> name table; the spec's example `tomeFlameLash` is illustrative (no such ability), the tests use `tomeEmberSpit`
- Result: spec R1 updated
- Evidence: tests/test_spellbooks.lua
- Next: unchanged

## 2026-12-10 15:37 | BUILD | T4/T5/T7 Abilities view, teach dialog, layouts; T6 skills; book rewards shown
- Did: new `UI/AbilitiesView.lua` (Layout with layers view/card/row/modal/modalPart/choiceRow/modalCard, companion switcher, PetView.Portrait area "abilities", 4 cards, books list, teach dialog: choose -> compare with `Model.DuelMoveCompare` arrows -> Learn via `Items.Use`, card flip + Burst), TOCs; AzeCaughtPanel: sixth tab "abilities" (46 px, step 49), `RestorableView`, refresh, Companion view row of the 4 move icons; ChallengesView: book icon on book task rows (`Model.ChallengeRows` row.book); ChallengeTracker prints "You got {book}"; DuelDev `book` command, icons check covers AbilitiesView.ICONS; skills guildgames-new-challenge (book field, podiums) and guildgames-new-item (section 4 spellbooks, economy row); README, CHANGELOG; 28 deDE strings; tests: test_load layout test (24 states, tabs, move row) and the flow in the window test
- Result: offline green; stub note: in test_load the stub's textures are their parent frame, so the flow test reads row data with rawget instead of IsShown
- Evidence: `luajit tests/run.lua` -> 506 passed, 0 failed
- Next: deploy, user QA (verify.md in-game checklist, game restart)

## 2026-12-10 15:37 | BLOCKED | In-game QA
- Needs: the user, after a game restart: verify.md in-game checklist 1-7
- Next: tick rows from the user's report; then done

## 2026-12-10 15:45 | VERIFY | In-game QA by the user
- Did: the user ran a full duel and tested learning from spellbooks
- Result: no problems reported; verify.md R1, R4, R8 IN-GAME, checklist 1-5 ticked
- Evidence: user report 2026-12-10 "did a full fight also tested the book learning"
- Next: not reported yet: checklist 6 (book icon on the Challenges task row, "You got Tome" line) and 7 (`/ggd duel icons`); then done

## 2026-12-10 15:48 | DONE | 097 closed
- Did: user accepted the unreported checks (task row book icon, icons check); spec, doc, INDEX set to done
- Result: done, not committed
- Evidence: luajit tests/run.lua -> 506 passed, 0 failed
- Next: 098 daily rotating spellbook shop
