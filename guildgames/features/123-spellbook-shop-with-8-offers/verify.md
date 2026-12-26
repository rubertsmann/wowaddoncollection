# 123 Spellbook shop with 8 offers: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> <N passed, 0 failed>
Result after work:    `luajit tests/run.lua` -> <N passed, 0 failed>

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | | | NOT-VERIFIED | | | |
| RF1 | | | NOT-VERIFIED | | | |

## In-game checklist (things only the user can do)
- [ ] 1. Shop at an innkeeper (or `/ggd shop books`): the spellbook section shows 8 offers in two rows (common, common, rare, epic each), nothing
  overlaps, the countdown to 00:00 UTC is shown.
- [ ] 2. Buy one: AzeCoin goes down, the row shows the Sold mark, a sparkle burst in the book's rarity colour plays on
  its icon, the Abilities tab glows. `/reload`: still sold today.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
