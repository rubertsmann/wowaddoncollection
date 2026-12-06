# 083 Challenges in-game validation and release gate: verification

Levels: `OFFLINE` | `IN-GAME` | `MULTI-CLIENT` | `READ-ONLY` | `NOT-VERIFIED`. Results of V1-V15 come from
`db.challengeValidation` in the dev SavedVariables (`GuildGames-Dev.lua`), recorded with `/ggd ch v`.

Baseline before work: `luajit tests/run.lua` -> 358 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 369 passed, 0 failed

| ID | Requirement / Review Focus | How verified | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | dev-only `/ggd ch` | "load: all TOC files ..." (ch only in the dev identity) | OFFLINE | suite | pass | 2026-12-06 |
| R2 | ch state | "challenge dev: /ggd ch state prints ...", "the state lines show ..." | OFFLINE | suite | pass | 2026-12-06 |
| R3 | ch week | "challenge dev: /ggd ch week shows ..." | OFFLINE | suite | pass | 2026-12-06 |
| R4 | reset week/run | "reset week and reset run ...", "reset week clears progress ..." | OFFLINE | suite | pass | 2026-12-06 |
| R5 | run short | "a short run lasts the set seconds and is not saved" | OFFLINE | suite | pass | 2026-12-06 |
| R6 | ch peer through the real path | "/ggd ch peer makes a simulated member complete ..." | OFFLINE | suite | pass | 2026-12-06 |
| R7 | ch pay | "/ggd ch pay settles ended weeks or says there is nothing" | OFFLINE | suite | pass | 2026-12-06 |
| R8 | ch v record | "/ggd ch v records a verdict ..." | OFFLINE | suite | pass | 2026-12-06 |
| R9 | release gate | "release gate: ..." (2 tests); TOC bumped to 1.3.0 -> 3 blockers | OFFLINE | log entry T1-T4 | pass | 2026-12-06 |
| R10 | 078 rows from V1-V16 | user checks in the dev copy, accepted | NOT-VERIFIED | user: "looks good and seem to work as expected" | accepted | 2026-12-06 |
| RF1 | no dev command / simulated peers in live | test_load identity check; tracker reads AllRecords only when IS_DEVELOPMENT_BUILD | OFFLINE | suite | pass | 2026-12-06 |
| RF2 | reset only in the dev db | the command exists only in the dev build (RF1) | OFFLINE | suite | pass | 2026-12-06 |
| RF3 | run short not saved | "a short run lasts ..." | OFFLINE | suite | pass | 2026-12-06 |
| RF4 | note with codes / 1 kB | "/ggd ch v records ..." (cut at 200, printed escaped) | OFFLINE | suite | pass | 2026-12-06 |
| RF5 | gate on CRLF / no version | "release gate: the rule itself ..." | OFFLINE | suite | pass | 2026-12-06 |
| V1-V16 | in-game steps (spec table) | user played the dev copy (panel, kills, multikill bar, run, goal past the target); no `/ggd ch v` verdicts were recorded | NOT-VERIFIED | user statement 2026-12-06 | accepted | 2026-12-06 |

## Accepted gaps
- R10, V1-V16: accepted by the user on 2026-12-06 ("looks good and seem to work as expected ... we will use the live
  version and data now to further validate"). Open on live: grouped play (V3, V9), AoE multikill (V6), guild chat
  line (V10), a second member (V13), the payout at the week end (V14), a deDE spider kill (V15).
