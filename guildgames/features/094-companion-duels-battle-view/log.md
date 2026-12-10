# 094 Companion duels: battle view: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-09 22:30 | PLAN | Feature created
- Did: scaffolded `features/094-companion-duels-battle-view/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-09 22:30 | PLAN | Spec written (companion duels plan, features 090-095)
- Did: filled spec.md (goal, requirements, design, tasks, review focus, checklist) and the verify.md rows; part of the six-feature companion duel plan 090 rules -> 091 protocol -> 092 invite -> 093 team pick -> 094 battle view -> 095 items
- Result: planned, no code yet; open questions listed in spec.md
- Evidence: n/a
- Next: wait for the user's answers to the open questions, then build 090 T1 (build order 090, 091, 092, 093, 094, 095)

## 2026-12-09 23:13 | DECISION | UI questions answered
- Did: Q1, Q2, Q6, Q7, Q8, Q9
- Result: spec.md requirements and Decisions updated
- Evidence: user answers to the 10 UI questions, 2026-12-09
- Next: wait for 093; design sketch in evidence/ui-walkthrough.md

## 2026-12-10 13:00 | DECISION | Spec made concrete
- Did: R5 move list from `Duel.Active(...).moves` (Duel.Moveset does not exist); R6 handler per engine event kind (move, item, hit, block, boost, heal, revive, faint, switch, win) + fallback; R4 sound; R7 end texts and winner pose; frame position not saved
- Result: no unknowns left
- Evidence: code read 2026-12-10 (Duel.lua, DuelMoves.lua, Arena.lua, Challenges.lua, Items.lua, ModelView.lua, Api.lua)
- Next: wait for 093

## 2026-12-10 14:00 | DECISION | Built on the offline session
- Did: depends only on 091 T1-T4; R10 view is session-driven, `both` mode perspective; verify steps use `/ggd duel bot | watch | both`
- Result: planned
- Evidence: user request 2026-12-10 (test mode without a second player, input detached from the network, control both sides)
- Next: wait for 093

## 2026-12-10 15:00 | DECISION | Clean UI: no overlap, icons first
- Did: R11 four-layer layout + overlap test, icon menu, turn marker, move icon instead of sentence; R12 particle and animation plans per element/effect (cast, travel, impact, statuses, legendary variant, 1.2 s limit, 80 particle pool, reduced option); T7-T9
- Result: planned; rules in `docs/ui-rules.md`
- Evidence: user messages 2026-12-10 ("make sure that ui doesnt overlap not even a little", "make clean ui a priority", icons instead of explaining text, particles and animations for abilities)
- Next: unchanged

## 2026-12-10 16:00 | DECISION | Model views normalized first
- Did: spec points at 094 T0 (shared `actor` preset, `ModelView.FACING`, an area on every view, portrait fallback icon, `PetView.Portrait`); 3D models line in the checklist
- Result: planned
- Evidence: review of the ModelView callers 2026-12-10 (pad/facing/area/fallback set per file; round portrait built by hand in TeamDialog and PetView)
- Next: 094 T0 before any duel view

## 2026-12-10 11:05 | NOTE | Earlier entry times
- Did: the DECISION entries above dated 13:00-16:00 were written before 11:00 on 2026-12-10 with guessed times; the order is right, the times are not
- Result: times from `date` from here on
- Evidence: `date` 2026-12-10 11:05
- Next: T0

## 2026-12-10 11:05 | BUILD | T0 model views normalized
- Did: `UI/ModelView.lua` preset `actor` (pad 1.8, quiet poses), `ModelView.FACING`, portrait fallback with `TypeIcon` (type icon by fighter `ty`, else a paw); `UI/PetView.lua` `PetView.Portrait` (the pet window uses it); `UI/TeamDialog.lua` cards use it; Runner (areas `runner`, `runnerMonster`), Lane Runner (`lanes`, `laneChaser`) and Survivor (`survivor`) use `actor` and `FACING`; the `/gg model` probe names area `probe`; docs/coding-conventions.md "3D models"; tests: test_model_view presets, facings, areas, portrait fallback; test_load PetView.Portrait
- Result: green. Survivor keeps `pad = 2`: its top-down camera math is tuned to it (no in-game evidence that 1.8 is enough)
- Evidence: `luajit tests/run.lua` -> 460 passed, 0 failed
- Next: T1 pure rows and texts in Model, T7 layout, T8 effect plans

## 2026-12-10 11:26 | BUILD | T1-T9 battle view
- Did: `Core/View/DuelModel.lua` (plates, turn, refusal and event texts, end, effect plans for every engine event, base move, item, status and catalog effect, contexts, reduced filter); `UI/DuelView.lua` (Layout of chrome/effects/scene/hud/plate/menu/card/modal layers, frame, actor views, plates, ring with tick, menu, move cards, switch slots, forfeit confirm, Escape asks, result for 5 s with the winner's emote, playback queue, particle budget, intro); option "Battle effects" in `UI/AzeCaughtOptions.lua`; TOCs, deDE, tests/run.lua; tests: test_duel_view_model (8), test_load layout over every state and the flow; README and CHANGELOG duel lines
- Result: green; dev copy deployed (new files: restart the game)
- Evidence: `luajit tests/run.lua` -> 470 passed, 0 failed
- Next: QA run

## 2026-12-10 11:26 | DEVIATION | DuelModel.lua, caption, T10 left out
- Did: pure part in `Core/View/DuelModel.lua` (not Model.lua); intro/switch lines in a caption; T10 optional cleanup not done; Survivor pad 2 kept; spec.md Design and Decisions updated
- Result: spec matches the code
- Evidence: spec.md
- Next: unchanged

## 2026-12-10 11:26 | BLOCKED | QA run in game
- Did: verify.md filled (R1-R12, RF2, RF4 OFFLINE; RF1, RF3, RF5 READ-ONLY), in-game checklist V1-V10, doc.md written
- Result: code-complete; status verifying; not committed
- Evidence: `luajit tests/run.lua` -> 470 passed, 0 failed
- Next: user: restart the game, verify.md V1-V9 (V10 needs a second dev-build member); then 095 battle items

## 2026-12-10 11:35 | VERIFY | First QA run: a full fight works; one bug, one wording
- Did: user ran `/ggd duel`, a full fight, /reload: "seems to work as expected"; reported: the top menu button should say "Fight" ("Kämpfen"), not "Attack"; switching companions kept the old 3D model and state
- Result: cause of the bug: the switch's slide-in step names the incoming slot, and `RunStep` took any step with a slot other than the active one for a heal on the bench and skipped it, so the model, the active slot and the plate never changed. Fixed in `UI/DuelView.lua` (the bench check leaves slide-ins alone; after every action `syncActors` puts each side's active companion on its model, in place and visible). The top button's tooltip is now `Text["Fight"]` ("Kämpfen"); README, CHANGELOG and doc.md say Fight
- Evidence: test_load duel view flow now checks the model's slot after a switch and a replacement (it fails with the old check: "expected 2, got 1"); `luajit tests/run.lua` -> 470 passed, 0 failed; dev copy deployed (3 files)
- Next: user: /reload, switch and replace in a duel (V6), the rest of V1-V9

## 2026-12-10 11:39 | VERIFY | QA run after the switch fix
- Did: user re-ran the QA after the fix; read the dev SavedVariables journal
- Result: user: "works fine - confirm everything works"; no addon error today in the log; R1-R8, R11, R12 IN-GAME; RF1, RF3, RF5 and V10 accepted open
- Evidence: GuildGames-Dev.lua 11:32 `[caught.duel]` lines of a full duel (move, hit, faint, switch, win, "Sieg!")
- Next: done

## 2026-12-10 11:39 | DONE | 094 closed
- Did: status done in spec.md, doc.md and INDEX.md; not committed (no commit asked)
- Result: done
- Evidence: verify.md
- Next: 095 battle items
