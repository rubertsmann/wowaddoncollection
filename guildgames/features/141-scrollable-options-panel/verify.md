# 141 Scrollable options panel: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 736 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 739 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | scroll frame + wheel, height from the sections | test_options_layout "every control lies inside its own section..." (content height = Layout sum), "sections stack..." | OFFLINE | 739 passed, 0 failed | pass | 2026-12-16 |
| R2 | Settings canvas and older options; width follows | same test (OnSizeChanged 800 -> 800, 300 -> 600); registration unchanged | OFFLINE | 739 passed | pass | 2026-12-16 |
| R2b | every section reachable in the real Settings window at UI scale 1.0 and the smallest | in-game checklist below | NOT-VERIFIED | needs the user | | |
| R3 | SECTIONS table, no overlap, controls inside their section | test_options_layout; mutation (duels height 100) failed with "duels Button at y -656..-680 is outside its section -566..-666" | OFFLINE | 739 passed | pass | 2026-12-16 |
| R4 | place kept while open, top on reopen | same test (OnRefresh keeps 120, OnShow -> 0) | OFFLINE | 739 passed | pass | 2026-12-16 |
| RF1 | no template -> plain frame + wheel | test "without the scroll template a plain scroll frame still scrolls with the wheel" | OFFLINE | 739 passed | pass | 2026-12-16 |
| RF2 | a later section grows the page, overlap caught | Layout sum + the mutation above | OFFLINE | 739 passed | pass | 2026-12-16 |
| RF3 | canvas resized -> width follows | OnSizeChanged checks | OFFLINE | 739 passed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] `/reload`, Options > AddOns > GuildGames AZEcaught: a scroll bar on the right; the wheel and the bar reach the
      Companion duels section with all three rows (In combat: pause duel at the bottom). Screenshot at UI scale 1.0.
- [ ] Same at the smallest UI scale; nothing cut on the right, the bar does not cover buttons.
- [ ] Scroll down, click a toggle: the page stays where it was. Switch to another category and back: it starts at the top.
- [ ] Enlarge the Settings window (if the client allows): no cut buttons.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
