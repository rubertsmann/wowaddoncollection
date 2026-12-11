# 110 Several active companions: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 10:43 | PLAN | Feature created
- Did: scaffolded `features/110-several-active-companions/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 10:43 | PLAN | Spec written (plan only)
- Did: filled spec.md: R1-R13, design (activeIDs/shownID with `active`/`activeID` kept as a mirror, PetCircle factory, big-view carousel, guild `cs` additive 2.5), T1-T8, RF1-RF6
- Result: plan ready; the user asked for a plan only, no code
- Evidence: features/110-several-active-companions/spec.md
- Next: user answers the open questions in spec.md (active limit, trainings, default layout, shared shown page), then T1

## 2026-12-11 10:58 | DECISION | Open questions answered
- Did: user answers recorded in spec.md: at most 6 active; one training per companion (arena `trainings` per uid, migration from `training`, mirror for 1.5.x); carousel default; one shared shown companion
- Result: spec has no open questions; T3 grew to M
- Evidence: spec.md Decisions
- Next: wait for the user's go, then T1 (data model, tests first in tests/test_azecaught_multi.lua)

## 2026-12-11 11:12 | DECISION | Ten plan questions answered
- Did: recorded the user's answers: same decay speed, refuse at the limit, peak = highest level, no care-all, badge for a non-shown companion in need (R15), activation order (R14), each circle moved on its own (R16), guild sees only the highest-TLevel active companion (R11 rewritten: no `cs`, no protocol change), duel pick preselects the active ones (R9)
- Result: spec updated; protocol line now "unchanged"; T4 reworked
- Evidence: spec.md Decisions
- Next: wait for the user's go, then T1 (data model, tests first in tests/test_azecaught_multi.lua)

## 2026-12-11 12:14 | BUILD | T1-T4 core: active list, life per companion, care and training per companion, strongest in the record
- Did: Core/Minigames/AzeCaught.lua: MAXIMUM_ACTIVE, CleanActive (activeIDs/shownID, mirror active/activeID), Shown/ActiveList/IsActive/SetShown/CycleShown/ClearActive/Strongest, Activate/Rest, Select = only active, death and release leave the list, Tick over every active companion (result.dead), Care/CareAvailability/CareItem take a uid (CareTarget), BuildSection c = Strongest, NotePeak = highest, sanitize lets an older version's activeID lead the list. Core/Minigames/Arena.lua: trainings per uid, TrainingOf/TrainingLeft(uid)/FinishTrainings/CancelTraining(uid)/MirrorTraining, sanitize merges an old training. Core/Game/Catcher.lua: deaths, reminders and finished trainings per companion. Tests: new tests/test_azecaught_multi.lua (13); old tests clear the companion with ClearActive.
- Result: core done; the UI still shows one companion
- Evidence: luajit tests/run.lua -> 590 passed, 0 failed (baseline 577)
- Next: T4 badge state in Model, T5 big view carousel + Activate/Rest, T6 pet view, T7 games

## 2026-12-11 12:34 | BUILD | T4-T7 UI: carousels, circles, Activate/Rest, layout option, team pick
- Did: Core/View/Model.lua (CarouselState, NextCirclePosition, CleanCirclePositions, layout setting, previous/next spots); UI/PetView.lua split into circles (buildCircle, RefreshCircle, SyncCircles, PlaceCircle, carousel arrows with a pulsing badge); UI/AzeCaughtPanel.lua (carousel arrows and dots, CarouselLayout, Activate/Rest instead of Make companion, rest confirm only with a running training); UI/ArenaView.lua (FighterState/Train per uid); UI/AzeCaughtOptions.lua (two layout icons); UI/TeamDialog.lua (active ones preselected); deDE strings; tests in test_pet_view and test_load
- Result: 592 passed, 1 failed. The new test_load block fails at "the big view's arrows with several active" (test_load.lua:751), even after Panel.Refresh(). Calling RefreshCompanion/RefreshCarousel directly runs without error with 3 active companions, but the arrows still read as hidden. Not yet explained.
- Evidence: luajit tests/run.lua -> 592 passed, 1 failed
- Next: find why widgets.carousel.previous:IsShown() is false after RefreshCarousel (check the stub frames, whether Panel.widgets is the same table, and whether RefreshCarousel exits early). Then T8 (README, CHANGELOG, doc.md, verify.md rows, skills), deploy, in-game QA

## 2026-12-11 14:17 | TEST | carousel arrow test fixed, deployed for QA
- Did: the failing check came from the test_load frame stub. Its CreateTexture returns the button itself, so the arrow's badge was the arrow, and hiding the badge hid the arrow. The test now gives each big-view arrow its own badge stub (tests/test_load.lua). The addon code is unchanged. A global stub change broke the LibDBIcon load, so it was not used.
- Result: 593 passed, 0 failed. Deployed to the dev copy.
- Evidence: `luajit tests/run.lua` -> "593 passed, 0 failed"; `python tools/pipeline/deploy.py guildgames` -> "GuildGames-Dev: 109 files, 11 written, 0 removed"
- Next: in-game QA by the user (/reload). Then T8 (README, CHANGELOG, doc.md, verify.md rows, guildgames-new-item skill note on care items targeting a uid). Not committed.

## 2026-12-11 14:30 | VERIFY | in-game QA by the user
- Did: the user checked 110 in game: activation, the big view and minimal carousels, a portrait per circle in the "one circle each" layout.
- Result: user: "visuals fit - carousel fit - activation works and also the portrait for each works as expected". R1, R6, R7 and R8 are IN-GAME; every other row is OFFLINE (verify.md).
- Evidence: user message 2026-12-11; luajit tests/run.lua -> "593 passed, 0 failed"
- Next: T8 docs

## 2026-12-11 14:30 | DOC | T8 docs, care item uid
- Did: verify.md, doc.md, README (Activate/Rest, the carousel, the layout option), CHANGELOG (Unreleased 1.6.0), the guildgames-new-item skill note (care items target a uid). Core/Minigames/Items.lua: the care effect passes context.uid to AzeCaught.CareItem (without one, the shown companion, as the shop uses it). Spec tasks and checklist ticked. Dev copy redeployed.
- Result: 593 passed, 0 failed
- Evidence: luajit tests/run.lua -> "593 passed, 0 failed"
- Next: DONE

## 2026-12-11 14:30 | DONE | 110 done (not committed)
- Did: status done in spec.md and INDEX.md. Every row is OFFLINE or IN-GAME.
- Result: done; the commit hash goes into INDEX.md once the user asks for a commit
- Evidence: verify.md
- Next: commit when the user asks (then put the hash in INDEX.md); next planned feature is 111 (the window stays open on the map or at death)
