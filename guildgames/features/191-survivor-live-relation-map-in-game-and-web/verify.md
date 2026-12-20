# 191 Survivor live relation map in game and web: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> <N passed, 0 failed>
Result after work:    `luajit tests/run.lua` -> <N passed, 0 failed>

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Families, synergies, path links in TS | test_survivor_relations + generator counts | NOT-VERIFIED | | | |
| R2 | Graph + LiveState model | test_survivor_relations | NOT-VERIFIED | | | |
| R3 | WoW map button in card menu, overlay, closes on pick/Escape | in-game | NOT-VERIFIED | | | |
| R4 | Web map from the model, no pause on open | page check | NOT-VERIFIED | | | |
| R5 | Dots on lit links + flash per strike, both hosts | in-game + browser | NOT-VERIFIED | | | |
| R6 | Overlay fits, no label overlap | test_survivor_relations layout | NOT-VERIFIED | | | |
| R7 | Lua vs JS LiveState equal | npm test (golden.mjs) | NOT-VERIFIED | | | |
| RF1 | Pick while map open closes map, no OnUpdate left | in-game | NOT-VERIFIED | | | |
| RF2 | Dropped upgrade link goes dark (flamesnake/pierce) | test_survivor_relations + parity | NOT-VERIFIED | | | |
| RF3 | Pings/dots capped under load | in-game, 120 monsters | NOT-VERIFIED | | | |
| RF4 | Ability without family fails a test | test_survivor_relations | NOT-VERIFIED | | | |
| RF5 | German labels at smallest scale | layout test + in-game | NOT-VERIFIED | | | |

## In-game checklist (things only the user can do)
- [ ] <exact steps, expected result>

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
