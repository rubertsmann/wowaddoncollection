# 165 Challenge tourist zones: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 694 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 697 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | The foot sampler's yards are also summed per map (the uiMap of the sample) | test_challenges "a zone counts once at 100 yards on foot; 6 zones pay ..."; test_challenge_tracker "walking on foot counts the yards for the map I am in; ..." | OFFLINE | 697 passed, 0 failed | pass | 2026-12-16 |
| R2 | Only on-foot yards count (taxi, flying, mounted and swimming give none | test_challenge_tracker "walking on foot counts the yards for the map I am in; ..." (not on foot: no yards); the sampler rules are test_challenges FootStep tests | OFFLINE | 697 passed, 0 failed | pass | 2026-12-16 |
| R3 | The per-map sums are per week, saved and sanitized (at most 200 maps, each capped at 100) | test_challenges "zone yards survive a reload, are sanitized and capped at 200 maps" | OFFLINE | 697 passed, 0 failed | pass | 2026-12-16 |
| R4 | Reaching 6 pays 40 AzeCoin and a rare spellbook once. | test_challenges "a zone counts once at 100 yards on foot; 6 zones pay ..." (+40 AzeCoin, rare book, paid once); "the same book for everyone" | OFFLINE | 697 passed, 0 failed | pass | 2026-12-16 |
| R5 | entry appended with a start week, pools valid, text fits | "pools are valid", test_store_and_locale; text width in game | OFFLINE (width NOT-VERIFIED) | 697 passed, 0 failed | pass; width open | 2026-12-16 |
| RF1 | a flight path over 6 zones | test_challenge_tracker "walking on foot counts the yards for the map I am in; ..." (taxi over a zone: none) | OFFLINE | 697 passed, 0 failed | pass | 2026-12-16 |
| RF2 | walking along a zone border, 60 + 60 yards in two maps | test_challenges "a zone counts once at 100 yards on foot; 6 zones pay ..." (60 + 60 in two maps: 0) | OFFLINE | 697 passed, 0 failed | pass | 2026-12-16 |
| RF3 | a sample with no map (inside an instance) | test_challenge_tracker "walking on foot counts the yards for the map I am in; ..." (no map: nothing, no error) | OFFLINE | 697 passed, 0 failed | pass | 2026-12-16 |
| RF4 | a micro map (cave, building floor) counts as its own zone | in-game check (T4) | NOT-VERIFIED | spec RF4 | open | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] `/ggd ch add zones6`, walk 100 yards in one zone: 1/6. Take a flight to another zone and land: no change until you walk 100 yards there.
- [ ] Walk into a cave or a building with its own map: note whether it counts as a zone (RF4; if it is easy to farm, map it to its parent).
- [ ] `/reload` half way through a zone: the yards are kept.
- [ ] The task row shows name and progress without "..." (EN and DE).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
