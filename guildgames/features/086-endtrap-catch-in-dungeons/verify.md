# 086 Endtrap (catch in dungeons): verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> `376 passed, 1 failed` (the failure came from the B017 work already in the tree; gone on rerun)
Result after T1:      `luajit tests/run.lua` -> `378 passed, 0 failed`

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | probe never raises, no range call in combat | "load: the dungeon probe survives secret, missing and raising reads"; `/ggd caught dungeonprobe` in the dev command smoke | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| R1 | probe output in a real dungeon | T2 data run | NOT-VERIFIED | needs the user's dungeon run | | |
| R2-R9 | Endtrap | T3-T6 | NOT-VERIFIED | not built yet (waits for T2) | | |
| RF1 | secret never compared/printed | probe test with a secret that raises on compare/index/tostring/concat | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| RF2-RF5 | | T3 | NOT-VERIFIED | not built yet | | |

## In-game checklist (things only the user can do)
- [ ] T2 data run: `/reload` (dev build deployed 2026-12-08), enter any dungeon. Target an enemy that is not pulled yet and run
  `/ggd caught dungeonprobe`. Then the same on an enemy in combat (no blocked-addon dialog expected), then on a boss
  (in or out of combat). Expected: one chat block per run; the journal keeps it (`/gg caught log 10 probe`).
- [ ] T6: Endtrap on a dungeon trash mob and on a boss; Magic/Final Trap greyed out at a dungeon target.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
