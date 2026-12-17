# 148 Guild companions page text fits: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 713 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 715 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | List rows: rank, owner, TLevel and hearts in their own rects; owner through FitText | test_load "guild companions page does not overlap ..." (row columns apart, inside the row, before the slider); FitText on rank, owner and numbers (READ-ONLY: fillGuildRow); the look in game | OFFLINE (look NOT-VERIFIED) | 715 passed, 0 failed | pass; look open | 2026-12-16 |
| R2 | TLevel and hearts as icons with numbers, fixed width in every language | layout test (12 px icon + 20/24 px number slots); test_azecaught "compact counts fit four characters" (up to a million hearts: "1M"); the icons in game | OFFLINE (icons NOT-VERIFIED) | 715 passed, 0 failed | pass; icons open | 2026-12-16 |
| R3 | Winner line, preview name and the eight badges in their rects, next to the model without touching it | layout test (winner full width under the page switch; name above the model; badges 2 px below it; list 4 px left of the preview) | OFFLINE | 715 passed, 0 failed | pass | 2026-12-16 |
| R4 | Pure `Panel.GuildLayout()` + overlap test with the long cases | layout test; the long text cases (12-letter owner, long German companion names) fit at run time through FitText: in game | OFFLINE (text cases NOT-VERIFIED) | 715 passed, 0 failed | pass; text cases in game | 2026-12-16 |
| R5 | Row hover keeps the info panel; truncated texts complete there | unchanged OnEnter -> `Panel.ShowGuildNpcInfo` (TLevel and hearts on top, the companion's name) | READ-ONLY | UI/AzeCaughtPanel.lua createGuildRow | open: hover in game | 2026-12-16 |
| RF1 | an owner with realm suffix | realm stripped as before, FitText on the rest (READ-ONLY: fillGuildRow) | READ-ONLY | | open: in game | 2026-12-16 |
| RF2 | negative hearts "-12" fit the hearts column | test_azecaught (-12, -2.5k, -1M) | OFFLINE | 715 passed, 0 failed | pass | 2026-12-16 |
| RF3 | selected-row highlight and "mine" tint cover the whole row | unchanged `SetAllPoints` on the row (READ-ONLY); in game | READ-ONLY | | open: in game | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] Arena > Guild, English and German client, UI scale 1.0 and the smallest: rank, owner, TLevel icon + number and
  hearts icon + number per row, nothing over another text; the preview name above the model; the eight badges below
  it; the winner line on one line. Shot to evidence/.
- [ ] A long owner name and a long German companion name: shrink, then "..."; hovering the row shows the info panel
  with the full name, TLevel and hearts. Shot to evidence/.
- [ ] The two icons show (Ability_Hunter_BeastTraining, INV_ValentinesCandy), no question mark.
- [ ] Select a row and hover: the blue highlight and the gold "mine" tint cover the whole row.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
