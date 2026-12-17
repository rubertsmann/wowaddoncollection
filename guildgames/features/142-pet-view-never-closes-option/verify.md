# 142 Pet view never closes option: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 739 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 739 passed, 0 failed (new checks are inside the existing test_load and test_options_layout tests)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Toggle in Options > Minimal view, `neverClose` default off | test_load "always open" block (default off, Set stores true); test_options_layout (button inside its section and the page) | OFFLINE | 739 passed; mutation x 460 -> layout test failed | pass | 2026-12-16 |
| R2 | Escape, map, menu, flight map, death, loading screen do not close the pet view | test_load: the pet view's name is not in `UISpecialFrames` | OFFLINE | 739 passed | pass | 2026-12-16 |
| R2b | the same in the client | in-game checklist 1-2 | NOT-VERIFIED | needs the user | | |
| R3 | `/gg` hides both; switch to full works; close during the fade stays closed | test_load: Toggle from full and from minimal, closing fade | OFFLINE | 739 passed | pass | 2026-12-16 |
| R4 | full window closed by Escape or its x -> pet view back | test_load: Escape and CloseFull bring the pet view, mode minimal | OFFLINE | 739 passed; mutation (return disabled) -> "always open: Escape on the full window brings the pet view back" failed | pass | 2026-12-16 |
| R5 | off: today's behaviour | test_load: off, Escape closes all, the x closes all; the existing 111 block unchanged and green | OFFLINE | 739 passed | pass | 2026-12-16 |
| RF1 | no `UISpecialFrames` churn | no list edits in the code; test_load checks the pet view's name is absent | OFFLINE | 739 passed | pass | 2026-12-16 |
| RF2 | on + hide in combat: hidden in combat, back after | unchanged code path (`PetView.Show` / combat events); not exercised with the option | READ-ONLY | | | |
| RF3 | on, Escape -> game menu opens | in-game checklist 2 | NOT-VERIFIED | needs the user | | |

## In-game checklist (things only the user can do)
- [ ] 1. Options > AddOns > GuildGames AZEcaught > Minimal view: "Always open: off" by default; click -> "Always open: on", tooltip shows two lines.
- [ ] 2. On, minimal view shown: press Escape -> the game menu opens, the minimal view stays. Open the map (M), die, take a flight path, zone through a loading screen -> it stays.
- [ ] 3. On: `/gg caught` (full window) then Escape -> the minimal view appears where the window's top-left corner was. Again with the window's x.
- [ ] 4. On: `/gg` or the minimap button -> both hidden, nothing comes back. Off: Escape on the full window -> nothing comes back (as before).
- [ ] 5. On + "In combat: hidden": enter combat -> hidden; leave combat -> back.

## Accepted gaps
- none yet
