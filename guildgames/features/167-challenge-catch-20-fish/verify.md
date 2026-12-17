# 167 Challenge catch 20 fish: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 702 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 704 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | A fishing loot window (`IsFishingLoot()` true at `LOOT_OPENED`) counts +1, at most once per 3 s | test_challenges "a fishing catch counts once per 3 seconds; ..."; test_challenge_tracker "a fishing loot window counts a fish; ..."; that the client answers `IsFishingLoot` truly: 149 probe P1 | OFFLINE (client answer NOT-VERIFIED) | 704 passed, 0 failed | pass; P1 open | 2026-12-16 |
| R2 | Corpse, chest and herb loot count nothing; a missing or secret `IsFishingLoot` counts nothing, never raises | test_load "challenge reads ... survive secrets and missing functions"; test_challenge_tracker (corpse loot) | OFFLINE | 704 passed, 0 failed | pass | 2026-12-16 |
| R3 | Reaching 20 pays 40 AzeCoin once | test_challenges "... 20 pay 40 AzeCoin and no book" | OFFLINE | 704 passed, 0 failed | pass | 2026-12-16 |
| R4 | entry appended with a start week, pools valid, text fits | "pools are valid", test_store_and_locale; text width in game | OFFLINE (width NOT-VERIFIED) | 704 passed, 0 failed | pass; width open | 2026-12-16 |
| RF1 | auto-loot closes the window at once | 149 probe P1 (`LOOT_OPENED` with auto loot) | NOT-VERIFIED |  | open | 2026-12-16 |
| RF2 | a fishing catch that is junk or empty | counts: the handler reads only `IsFishingLoot`, not the items (test_challenge_tracker) | OFFLINE | 704 passed, 0 failed | pass | 2026-12-16 |
| RF3 | fishing in a group | test_challenge_tracker "... a group do not" | OFFLINE | 704 passed, 0 failed | pass | 2026-12-16 |
## In-game checklist (things only the user can do)
- [ ] `/ggd ch add fish20`, fish twice and loot both (once with auto loot): 2/20. Loot a corpse: no change.
- [ ] The task row shows name and progress without "..." (EN and DE).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
