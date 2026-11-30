# 062 Reagent tree in mail compose: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 445 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 452 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | "+" only where a known recipe makes the item | "reagent tree: expand shows the reagents ..." (bolt expandable, thread not) | OFFLINE | 452 passed | pass | 2026-11-30 |
| R2 | expand one level, again per level, "-" folds | "reagent tree: collapse drops every level ..."; emulator: Steel Bar -> Iron Bar -> Iron Ore | OFFLINE | 452 passed; evidence/sim-reagent-tree.png | pass | 2026-11-30 |
| R3 | child need = parent missing x count (full need when nothing missing) | "... expand shows the reagents for what is missing ...", "a parent fully in the bags breaks down into its full need" | OFFLINE | 452 passed | pass | 2026-11-30 |
| R4 | children behave like reagent lines, auto-selected in a reagent mail | "... the bags' part goes into the mail"; emulator | OFFLINE | 452 passed | pass | 2026-11-30 |
| R5 | (dropped by the user: the indented view shows the path) | path tooltip removed | n/a | | dropped | 2026-11-30 |
| R6 | bag cap over lines | "reagent tree: the same item on two lines never exceeds the bags" | OFFLINE | 452 passed | pass | 2026-11-30 |
| R7 | crafter's recipe first, else lowest id | "reagent tree: the crafter's recipe wins, else the lowest id ..." | OFFLINE | 452 passed | pass | 2026-11-30 |
| R8 | loop / depth guard | "reagent tree: a recipe loop stops expanding" | OFFLINE | 452 passed | pass | 2026-11-30 |
| RF1 | shared item, bags short | as R6 | OFFLINE | 452 passed | pass | 2026-11-30 |
| RF2 | recipe loop from a peer | as R8 | OFFLINE | 452 passed | pass | 2026-11-30 |
| RF3 | parent fully in bags | as R3 | OFFLINE | 452 passed | pass | 2026-11-30 |
| RF4 | collapse with children in the mail | "reagent tree: collapse drops every level under the line and its selection" | OFFLINE | 452 passed | pass | 2026-11-30 |
| RF5 | reagent count 0 / no reagents | `Store.SanitizeCatalogEntry` rejects counts < 1; `breakdown` skips them | READ-ONLY | Core/Data/Store.lua:667 | ok | 2026-11-30 |

Emulator: wow-ui-sim v0.1.41 with evidence/sim-tree.lua (fake bags and items), 0 Lua errors.

## In-game checklist (things only the user can do)
- [ ] Mailbox, Create mail on a request with a bolt/bar reagent you lack: "+" shows, click: cloth/ore lines under it with the missing amount; Create Mail attaches them.
- [ ] V1: `/dump C_TradeSkillUI.GetRecipeSchematic(<multi-yield recipe id>, false)` shows quantityMin / quantityMax or not.

## Accepted gaps
- none yet
