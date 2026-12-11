# 111 Window stays open on map and death: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 10:43 | PLAN | Feature created
- Did: scaffolded `features/111-window-stays-open-on-map-and-death/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 10:43 | PLAN | Spec written (plan only)
- Did: filled spec.md: cause read from code (UI/Window.lua:577 UISpecialFrames -> client CloseAllWindows on world map and death), approach B (re-open after a client close, Escape unchanged), probe first
- Result: plan ready; the user asked for a plan only, no code
- Evidence: features/111-window-stays-open-on-map-and-death/spec.md
- Next: user answers the duel-view question; then T1 probe in the dev build

## 2026-12-11 10:58 | DECISION | Duel battle view in scope (map only)
- Did: user answer recorded: the battle view also survives the map; death not needed (the duel is cancelled). Added R6, T2b, RF5, shared helper
- Result: plan updated
- Evidence: spec.md Decisions
- Next: wait for the user's go, then T1 probe in the dev build

## 2026-12-11 11:12 | DECISION | Game menu and flight map in scope
- Did: added R7, T2a, RF6: the window also survives the game menu (micro menu) and the flight map; Escape stays the closer
- Result: spec updated; the probe (T1) now also covers the game menu and the taxi map
- Evidence: spec.md Decisions
- Next: wait for the user's go, then T1 probe in the dev build

## 2026-12-11 14:36 | BUILD | probe and fix together (T1 code, T2, T2a, T2b)
- Did: the probe and the fix ship in one build so one in-game run checks both. Core/View/Model.lua: Model.ClientClosed(hideTime, mark). UI/Helpers.lua: UIHelpers.MarkClientClose, WatchClientPanels (HookScript OnShow on WorldMapFrame, GameMenuFrame, TaxiFrame, FlightMapFrame, hooked again on ADDON_LOADED), a PLAYER_DEAD mark, AfterHide (decides on the next frame, writes the journal line caught.window.hidden with frame, by and reopened; the dev build adds a short stack). UI/Window.lua: UI.NoteFullHidden re-opens without a fade for map/menu/taxi/death; it stays closed during the closing fade or in the pet view mode. UI/DuelView.lua: OnHidden waits one frame; the map brings the battle view back while the duel runs; otherwise DuelView.AfterHidden (the old give-up confirm or close).
- Result: 595 passed, 0 failed. Deployed to the dev copy.
- Evidence: luajit tests/run.lua -> "595 passed, 0 failed"; deploy -> "GuildGames-Dev: 109 files, 4 written, 0 removed" (see the deploy output); new tests/test_window_close.lua; the test_load window block (map, menu, taxi, death, Escape while dead, fade, pet view mode) and the duel view map block
- Next: in-game run by the user (T1 probe + T3 pet view): map, death, game menu by the micro button, flight master, Escape, map mid-duel; then /gg caught log 20 window.hidden. Record the facts in docs/api-findings.md, then T4 docs

## 2026-12-11 14:43 | VERIFY | in-game: the window stays open
- Did: the user checked the dev build in game.
- Result: user: "stays open". R1 IN-GAME; R2, R3, R6, R7 OFFLINE; R4, R5, RF4, RF5 READ-ONLY; RF2 (map in combat) NOT-VERIFIED.
- Evidence: user message 2026-12-11; luajit tests/run.lua -> "595 passed, 0 failed"
- Next: T4 docs

## 2026-12-11 14:43 | DOC | T4 docs, status verifying
- Did: verify.md, doc.md, CHANGELOG (Unreleased 1.6.0), docs/api-findings.md (client paths that hide UISpecialFrames). Status verifying: the READ-ONLY and NOT-VERIFIED rows stay open.
- Result: ready to commit with 110
- Evidence: verify.md
- Next: per case in game (death, menu, flight map, map mid-duel, map in combat) and /gg caught log 20 window.hidden; then done
