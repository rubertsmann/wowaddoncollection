# 163 Challenge big game kills: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 691 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 692 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | A kill of a creature with type 2 (dragonkin), 4 (elemental) or 5 (giant) counts +1 | test_challenges "big game counts dragonkin, elementals and giants only; ..." (types 2/4/5 count, 1 and none do not) | OFFLINE | 692 passed, 0 failed | pass | 2026-12-16 |
| R2 | Reaching 15 pays 50 AzeCoin once | same test (completed on the 15th, +50 AzeCoin, BookFor nil); "the same book for everyone" (no book) | OFFLINE | 692 passed, 0 failed | pass | 2026-12-16 |
| R3 | entry appended with a start week, pools valid, text fits | "pools are valid" (from on a Monday), test_store_and_locale (deDE keys); text width in game | OFFLINE (width NOT-VERIFIED) | 692 passed, 0 failed | pass; width open | 2026-12-16 |
| RF1 | a creature whose type was never read (collection entry without `st.type`) | same test: `{}` and nil details match nothing, no error | OFFLINE | 692 passed, 0 failed | pass | 2026-12-16 |
| RF2 | the name is the longest of the set and may not fit 190 px | name shortened to "Big game: kill 15" / "Großwild: 15 Siege" in plan review | READ-ONLY (in-game row check open) | spec Decisions | | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] `/ggd ch add biggame15`, kill an elemental (or dragonkin/giant) that fought you: 1/15. Kill a beast: no change.
- [ ] The task row shows name and progress without "..." (EN and DE).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
