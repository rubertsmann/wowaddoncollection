# 095 Companion duels: battle items: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-09 22:30 | PLAN | Feature created
- Did: scaffolded `features/095-companion-duels-battle-items/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-09 22:30 | PLAN | Spec written (companion duels plan, features 090-095)
- Did: filled spec.md (goal, requirements, design, tasks, review focus, checklist) and the verify.md rows; part of the six-feature companion duel plan 090 rules -> 091 protocol -> 092 invite -> 093 team pick -> 094 battle view -> 095 items
- Result: planned, no code yet; open questions listed in spec.md
- Evidence: n/a
- Next: wait for the user's answers to the open questions, then build 090 T1 (build order 090, 091, 092, 093, 094, 095)

## 2026-12-09 22:45 | DECISION | Open questions answered
- Did: recorded the user's answer in spec.md Decisions: : user: use Healing Draught and Smelling Salts.
- Result: no open questions left
- Evidence: user message 2026-12-09
- Next: wait for 090, then T1

## 2026-12-10 13:00 | DECISION | Spec made concrete
- Did: R2 ids, prices (20/40 AzeCoin), group `duel`, refusal at full health, revive target pick; R3 consume moment; R6 economy table to AzeCoin; target 1.5.0
- Result: no unknowns left
- Evidence: code read 2026-12-10 (Duel.lua, DuelMoves.lua, Arena.lua, Challenges.lua, Items.lua, ModelView.lua, Api.lua)
- Next: wait for 094

## 2026-12-10 14:00 | DECISION | Test mode renamed
- Did: T3 verifies with `/ggd duel bot`
- Result: planned
- Evidence: user request 2026-12-10 (test mode without a second player, input detached from the network, control both sides)
- Next: wait for 094

## 2026-12-10 15:00 | DECISION | Clean UI: no overlap, icons first
- Did: R7: icon row with badges, portrait target pick, item effect plans (T5)
- Result: planned; rules in `docs/ui-rules.md`
- Evidence: user messages 2026-12-10 ("make sure that ui doesnt overlap not even a little", "make clean ui a priority", icons instead of explaining text, particles and animations for abilities)
- Next: unchanged

## 2026-12-10 16:00 | DECISION | Model views normalized first
- Did: spec points at 094 T0 (shared `actor` preset, `ModelView.FACING`, an area on every view, portrait fallback icon, `PetView.Portrait`); 3D models line in the checklist
- Result: planned
- Evidence: review of the ModelView callers 2026-12-10 (pad/facing/area/fallback set per file; round portrait built by hand in TeamDialog and PetView)
- Next: 094 T0 before any duel view

## 2026-12-10 11:50 | BUILD | T1-T5 battle items
- Did: T1 `Core/Minigames/DuelMoves.lua` (RegisterItemEffect from the catalog, `target = "fainted"`, FaintedSlots, healingDraught 35%, smellingSalts 25% on the bench); T2 `Core/Minigames/Items.lua` (group `duel`, kind `battle`, 20/40 AzeCoin, EFFECTS.battle refuses outside a duel), `UI/ShopView.lua` (no Use, a hint); T3+T5 `UI/DuelView.lua` (Items menu: bag-slot icons with count badges; target pick: `PetView.Portrait` round portraits, only fainted ones; item consumed after the session took the action), `Core/View/DuelModel.lua` refusal texts; T4 both skills (battle section 3, AzeCoin economy); deDE; README; CHANGELOG
- Result: built; `Duel.lua` unchanged (item action and limit were in 090)
- Evidence: `luajit tests/run.lua` -> 478 passed, 0 failed (baseline 470); new: test_duel x4, test_duel_remote "a peer's fourth battle item", test_items "a battle item is only used by a duel", test_load "the duel Items menu ..." and the overlap states (0-9 items, 1-6 targets), test_duel_view_model "battle items play their icon ..."; deploy "GuildGames-Dev: 92 files, 7 written, 0 removed"
- Next: QA run in game (verify.md checklist)

## 2026-12-10 11:50 | DEVIATION | no duelEffect field; consume after the submit
- Did: spec R1/R3/Design/Decisions updated: the effect is DuelMoves.ITEMS[item id]; the item is taken when Session:Submit returned ok (Duel.Apply and the `act` in the same call)
- Result: spec matches the code
- Evidence: spec.md Decisions 2026-12-10
- Next: unchanged

## 2026-12-10 11:50 | BLOCKED | in-game QA run
- Did: nothing yet
- Result: needs the user: /reload (no new files), `/ggd caught setup items` (3 of every item), `/ggd duel bot`, then the checklist in verify.md
- Evidence: -
- Next: user's QA run

## 2026-12-10 11:56 | VERIFY | QA run
- Did: user ran V1-V6 and reloaded; read the dev SavedVariables log
- Result: user: "worked as expected reloaded"; no addon error today (the only ERROR lines are from 2026-11-29 and 2026-12-04)
- Evidence: GuildGames-Dev.lua 11:54:16 `[caught.item.use] an item was used :: item=healingDraught left=2`, `[caught.duel] ... setzt Heiltrank ein.`; Smelling Salts not in that file (count 3), on the user's word
- Next: done

## 2026-12-10 11:56 | DONE | 095 closed
- Did: status done in spec.md, doc.md, INDEX.md; not committed (no commit asked)
- Result: done
- Evidence: verify.md
- Next: 096 (100 abilities catalog, in progress)
