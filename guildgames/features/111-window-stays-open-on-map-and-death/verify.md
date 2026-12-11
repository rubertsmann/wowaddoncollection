# 111 Window stays open on map and death: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 593 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 595 passed, 0 failed

Offline: `tests/test_window_close.lua` (the pure decision) and the `tests/test_load.lua` window block (map, menu, taxi,
death, Escape while dead, closing fade, pet view mode) and duel view block (map mid-duel). In game: the user's run on
2026-12-11 answered "stays open" without naming each case.

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | world map keeps the window | test_load window block "map: open again"; in game | IN-GAME | user 2026-12-11 "stays open" | pass | 2026-12-11 |
| R2 | death keeps the window | test_load window block "death: open again" | OFFLINE | 595 passed, 0 failed | pass | 2026-12-11 |
| R3 | Escape still closes, also while dead | test_load "Escape while dead closes it"; "window close: an earlier mark ... is the player's close" | OFFLINE | 595 passed, 0 failed | pass | 2026-12-11 |
| R4 | pet view unaffected (not in UISpecialFrames) | code: PetView never joins UISpecialFrames | READ-ONLY | UI/PetView.lua | open | 2026-12-11 |
| R5 | no protected call, no taint | code: HookScript only on client frames, our own frame shown | READ-ONLY | UI/Helpers.lua | open | 2026-12-11 |
| R6 | map mid-duel keeps the battle view | test_load "the map keeps the battle view", "no give-up confirm after the map" | OFFLINE | 595 passed, 0 failed | pass | 2026-12-11 |
| R7 | game menu and flight map keep the window | test_load window block "menu: open again", "taxi: open again" | OFFLINE | 595 passed, 0 failed | pass | 2026-12-11 |
| RF1 | Escape while dead stays closed | test_load "Escape while dead closes it" | OFFLINE | 595 passed, 0 failed | pass | 2026-12-11 |
| RF2 | map in combat: no taint | needs a map opened in combat with /console scriptErrors 1 | NOT-VERIFIED | | open | |
| RF3 | map during the closing fade stays closed | test_load "a map during the closing fade keeps it closed" | OFFLINE | 595 passed, 0 failed | pass | 2026-12-11 |
| RF4 | re-opened window waits under the map | code: strata MEDIUM under the full-screen map | READ-ONLY | UI/Window.lua | open | 2026-12-11 |
| RF5 | duel ended in the map's frame: no return | code: `wanted` needs the same session and phase ~= "ended" | READ-ONLY | UI/DuelView.lua | open | 2026-12-11 |
| RF6 | Escape closes without the game menu; second Escape opens it | client rule; test: a hide without a mark closes | OFFLINE | 595 passed, 0 failed | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [x] World map: the window stays (user, 2026-12-11 "stays open")
- [ ] Death, game menu by the micro button, flight map, map mid-duel, the pet view; `/gg caught log 20 window.hidden`
- [ ] Map opened in combat with `/console scriptErrors 1`: no error

## Accepted gaps
- none yet
