# 186 Survivor TypeScript single source with web and addon export: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 797 passed, 0 failed (tag guildgames-survivor-pre-ts = 9e598cc)
Result after work:    `luajit tests/run.lua` -> <N passed, 0 failed>

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | see spec.md | | NOT-VERIFIED | | | |
| R2 | see spec.md | | NOT-VERIFIED | | | |
| R3 | see spec.md | | NOT-VERIFIED | | | |
| R4 | see spec.md | | NOT-VERIFIED | | | |
| R5 | see spec.md | | NOT-VERIFIED | | | |
| R6 | see spec.md | | NOT-VERIFIED | | | |
| R7 | see spec.md | | NOT-VERIFIED | | | |
| R8 | see spec.md | | NOT-VERIFIED | | | |
| R9 | see spec.md | | NOT-VERIFIED | | | |
| R10 | see spec.md | | NOT-VERIFIED | | | |
| RF1 | see spec.md | | NOT-VERIFIED | | | |
| RF2 | see spec.md | | NOT-VERIFIED | | | |
| RF3 | see spec.md | | NOT-VERIFIED | | | |
| RF4 | see spec.md | | NOT-VERIFIED | | | |
| RF5 | see spec.md | | NOT-VERIFIED | | | |
| RF6 | see spec.md | | NOT-VERIFIED | | | |

## In-game checklist (things only the user can do)
- [ ] T13: after deploy + game restart: start a free Survivor run, first pick, level up, element menu, Bomb, Give up; no Lua error, looks and feels as before
- [ ] T13: a staked run: payout booked as before, /reload mid-run books the reached percent

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
