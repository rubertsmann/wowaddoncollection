# 092 Companion duels: invite at a guild member's nameplate: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-09 22:30 | PLAN | Feature created
- Did: scaffolded `features/092-companion-duels-invite-at-a-guild-member-s-nameplate/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-09 22:30 | PLAN | Spec written (companion duels plan, features 090-095)
- Did: filled spec.md (goal, requirements, design, tasks, review focus, checklist) and the verify.md rows; part of the six-feature companion duel plan 090 rules -> 091 protocol -> 092 invite -> 093 team pick -> 094 battle view -> 095 items
- Result: planned, no code yet; open questions listed in spec.md
- Evidence: n/a
- Next: wait for the user's answers to the open questions, then build 090 T1 (build order 090, 091, 092, 093, 094, 095)

## 2026-12-09 22:45 | DECISION | Open questions answered
- Did: recorded the user's answer in spec.md Decisions: : user: invite range 28 yd (the catch range).
- Result: no open questions left
- Evidence: user message 2026-12-09
- Next: wait for 090, then T1

## 2026-12-09 23:13 | DECISION | UI questions answered
- Did: Q3 greyed button, Q4 popup + sound
- Result: spec.md requirements and Decisions updated
- Evidence: user answers to the 10 UI questions, 2026-12-09
- Next: wait for 091

## 2026-12-10 13:00 | DECISION | Spec made concrete
- Did: one option key (`caught.duelAllow`); R1 instance check is mine only, version via Arena.VersionOf, companions via record `caught.rc`, range poll 0.5 s; R3 refusal texts; R4 sound and Escape mechanics
- Result: no unknowns left
- Evidence: code read 2026-12-10 (Duel.lua, DuelMoves.lua, Arena.lua, Challenges.lua, Items.lua, ModelView.lua, Api.lua)
- Next: wait for 091

## 2026-12-10 14:00 | DECISION | Prompt test via loopback
- Did: T4 verifies with `/ggd duel loop in` (091 R12) instead of `/ggd duel sim`
- Result: planned
- Evidence: user request 2026-12-10 (test mode without a second player, input detached from the network, control both sides)
- Next: wait for 091 T10

## 2026-12-10 15:00 | DECISION | Clean UI: no overlap, icons first
- Did: R7: button badges instead of reason texts, refusal badges, icon prompt 220 x 64, layouts + overlap test (T6)
- Result: planned; rules in `docs/ui-rules.md`
- Evidence: user messages 2026-12-10 ("make sure that ui doesnt overlap not even a little", "make clean ui a priority", icons instead of explaining text, particles and animations for abilities)
- Next: unchanged

## 2026-12-10 10:43 | TEST | Baseline
- Did: ran the suite before any 092 code (091 closed)
- Result: green
- Evidence: `luajit tests/run.lua` -> 448 passed, 0 failed
- Next: T1

## 2026-12-10 10:43 | BUILD | T1-T6 button, prompt, option
- Did: `DuelSession.CanInvite` + table test; `Api.PlayerFacts`, `Api.UnitIsTarget`; `Duels.LocalSeat`/`AddPromptHandler`/`Settings`/`localSeatFor`; new `UI/DuelInvite.lua` (button, Layout, badges, pending ring, refusal badge + chat line), new `UI/DuelPrompt.lua` (prompt, Layout, ✓/✗, Escape declines, closes when the invite ends); option "Duel invites" in `UI/AzeCaughtOptions.lua`; DuelDev uses the shared seat; deDE strings; TOCs; tests: CanInvite table, layouts, prompt flow, button states with stubbed unit reads
- Result: all green
- Evidence: `luajit tests/run.lua` -> 452 passed, 0 failed
- Next: deploy, QA run

## 2026-12-10 10:43 | DEVIATION | Option key, file place, combat greys
- Did: option is `db.ui.duels.allow` (account-wide) not `caught.duelAllow`; the button is `UI/DuelInvite.lua` not Core/Game (frames; Events loads last in Core/Game); combat greys the button (R1b) instead of hiding (RF2 wording); README/CHANGELOG with 094. spec.md Design, checklist and Decisions updated
- Result: spec matches the code
- Evidence: spec.md
- Next: unchanged

## 2026-12-10 10:43 | BLOCKED | QA run in game
- Did: verify.md filled (OFFLINE rows with test names; R2, R6, RF1, RF4 READ-ONLY), doc.md written, dev copy deployed (89 files, 9 written; new files: restart the game)
- Result: code-complete and offline-green; status verifying; not committed
- Evidence: `luajit tests/run.lua` -> 452 passed, 0 failed
- Next: user: verify.md Q1-Q7 (Q5 alone with `/ggd duel loop in`; Q1-Q4 need a guild member on the dev build); then 093

## 2026-12-10 10:46 | DONE | QA run accepted
- Did: read GuildGames-Dev.lua: 10:46:35 `[duel.invited]` and `[duel.prompt]` from `/ggd duel loop in`; user: "seems to work next feature"; verify.md R4 IN-GAME, Q5 ticked, other in-game rows accepted
- Result: status done (not committed)
- Evidence: SavedVariables GuildGames-Dev.lua 10:46:35 lines; `luajit tests/run.lua` -> 452 passed, 0 failed
- Next: 093 team pick
