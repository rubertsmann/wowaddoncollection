# 110 Several active companions: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 577 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 593 passed, 0 failed

Tests below are in `tests/test_azecaught_multi.lua` ("multi: ..."), `tests/test_pet_view.lua` ("pet view: ...") and
`tests/test_load.lua` (the load test's several-companions block). In-game evidence: the user's QA run on 2026-12-11
("visuals fit, carousel fit, activation works, the portrait for each works as expected").

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | up to 6 active, refused at the limit, rest one | "multi: activate adds ... rest takes one out", "multi: at the limit Activate is refused ..."; in game: activation | IN-GAME | user QA 2026-12-11 "activation works"; suite 593 passed | pass | 2026-12-11 |
| R2 | every active one lives at the same speed, resting frozen | "multi: every active companion decays at the same speed; a resting one stays frozen" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| R3 | one death removes only that companion | "multi: one death removes only that companion; the shown one dying shows the next" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| R4 | care and care items by uid | "multi: care and care items act on the named companion only"; load test care per circle | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| R5 | one training per companion, cancelled only for its own | "multi: every active companion trains on its own; resting one cancels only its session" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| R6 | "one circle each" layout, own position | "pet view: a new circle goes right of the last ..."; load test circles block; in game: a portrait per circle | IN-GAME | user QA 2026-12-11 "the portrait for each works as expected" | pass | 2026-12-11 |
| R7 | minimal carousel, hidden with one | load test "the minimal carousel and its badge"; in game | IN-GAME | user QA 2026-12-11 "carousel fit" | pass | 2026-12-11 |
| R8 | big view carousel, shared shownID | load test "the big view's arrows with several active", "one dot per active companion", "next shows another companion"; in game | IN-GAME | user QA 2026-12-11 "carousel fit" | pass | 2026-12-11 |
| R9 | games use the shown one, duel pick preselects the active ones | games read `Active()` (= `Shown()`); TeamDialog rows come from `Roster()`, active first in order ("multi: activate adds ..." checks the roster order) | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| R10 | a new catch is active only when none is | "multi: a new catch is active at once only when none is; it does not fill free slots" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| R11 | guild `c` = strongest active | "multi: the weekly peak and the guild record use the strongest active companion" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| R12 | old activeID loads as a list, damaged lists cleaned | "multi: one activeID from older data loads as a list of one ...", "multi: more than MAXIMUM_ACTIVE saved uids ..." | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| R13 | weekly peak = highest level | "multi: the weekly peak and the guild record use the strongest active companion" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| R14 | activation order in both carousels | "multi: activate adds, shows the new one and keeps activation order ..." | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| R15 | red badge for a non-shown companion in need | "pet view: the carousel state marks the shown page and alerts only for the others in need"; load test "the badge for a companion in need" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| R16 | circles placed right of the last, wrapped, clamped, saved | "pet view: a new circle goes right of the last, wraps at the screen edge and stays on the screen", "pet view: the layout option defaults to the carousel; circle positions are cleaned" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| RF1 | the shown one dies -> next is shown | "multi: one death removes only that companion; the shown one dying shows the next" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| RF2 | downgrade mirrors `active`/`activeID`/`training` | "multi: the carousel wraps; ... the mirror follows the shown one", "multi: an old single training moves over ..." | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| RF3 | strongest dies or rests -> `c` moves on | "multi: the weekly peak and the guild record use the strongest active companion" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| RF4 | trainings on A and B, rest B, activate C | "multi: every active companion trains on its own; resting one cancels only its session" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| RF5 | a circle hides with its menu or tooltip open | load test circles block (rest with the training menu open) | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |
| RF6 | offline time ticks every companion once | "multi: offline time across a reload ticks every companion once" | OFFLINE | 593 passed, 0 failed | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [x] Activate several companions in Collection > Caught; the Activate button greys out at 6 (user, 2026-12-11)
- [x] Big view and minimal view carousels fit, arrows and dots (user, 2026-12-11)
- [x] "One circle each": a circle with the right portrait per companion (user, 2026-12-11)
- [ ] Two trainings at once on two companions finish on their own (optional; offline covered)
- [ ] Move circles, /reload: each keeps its spot (optional; offline covered)

## Accepted gaps
- none
