# 117 Catch a dungeon boss after the win: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 632 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 637 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | window after a won boss duel, model, rope, close gives up the attempt | test_dungeon_catch "dungeon catch window: waits for the duel view, ..." (fake frames) | OFFLINE | 637 passed, 0 failed | pass (look in game open) | 2026-12-11 |
| R2 | throw animation, boss shrinks into the rope with a burst | same test (tweens fly, shrink, linger run, window closes) | OFFLINE | 637 passed, 0 failed | pass (look in game open) | 2026-12-11 |
| R3 | first win always catches, stored at the win, reload keeps it | test_dungeon_catch "the first win leaves the boss pending ...", "a reload keeps the pending catch ..." | OFFLINE | 637 passed, 0 failed | pass | 2026-12-11 |
| R4 | joins like a trap catch: id, name, look, type, worldboss, origin dungeon | test_dungeon_catch "the first win ... adds the boss as a boss" | OFFLINE | 637 passed, 0 failed | pass | 2026-12-11 |
| R5 | caught or released: no second catch | test_dungeon_catch "... a release never brings it back ..." | OFFLINE | 637 passed, 0 failed | pass | 2026-12-11 |
| RF1 | reload or closed window: still pending, catch once | test_dungeon_catch (reload, close, Escape during the animation) | OFFLINE | 637 passed, 0 failed | pass | 2026-12-11 |
| RF2 | older build loads a dungeon-caught companion | CleanInfo rebuilds `info` without `dg` in 1.8.0; companion kept (READ-ONLY reasoning on 1.8.0 code) | READ-ONLY | AzeCaught.CleanInfo 1.8.0 | reasoned | 2026-12-11 |
| RF3 | wrong model id: a fallback look | PetView.Portrait type-icon fallback (ModelView.SetFallbackIcon) | READ-ONLY | UI/DungeonCatch.lua Open | reasoned | 2026-12-11 |

## In-game checklist (things only the user can do)
- [ ] 1. `/ggd dungeon reset ragefire`, `/ggd dungeon talk ragefire 1`, Fight, `/ggd duel win`: after the duel view
  closes the catch window opens (boss model, glowing rope, tooltip on hover).
- [ ] 2. Close it (X or Escape): `/ggd dungeon state` says "to catch: 1 Oggleflint"; `/ggd dungeon ring ragefire`
  shows Oggleflint with a rope badge; a click anywhere on the portrait opens the catch window again.
- [ ] 3. Click the rope: the rope flies to the boss, shockwave and sparkles, the boss shrinks, a gold and green burst,
  the window closes; chat "You caught Oggleflint! (+...)"; the companion list shows it, its tooltip says "Caught <date>
  in Ragefire Chasm".
- [ ] 4. `/reload` between the win and the click (`/ggd dungeon beat ragefire 2`, `/reload`, `/ggd dungeon catch`):
  the catch still works once.
- [ ] 5. The ring's click: clicking the middle of a portrait (on the model) opens the dialogue (was only the edge).
- [ ] 6. A won duel shows a gold shockwave and confetti around "Victory!".

## Accepted gaps
- none yet
