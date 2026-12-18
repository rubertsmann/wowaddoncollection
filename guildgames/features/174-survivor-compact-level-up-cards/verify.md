# 174 Survivor compact level-up cards: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 770 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 771 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | offer up to 5, fewer when fewer open, Heal only when none | test_survivor "heal fallback ... never an empty or duplicate card" (1..OFFER_SIZE, 60 seeds); test_games_ui card test (3 choices -> cards 4-5 hidden) | OFFLINE | 771 passed, 0 failed | pass | 2026-12-18 |
| R2 | face = icon + one-line name + group icon; Heal without group icon | test_games_ui survivor card test (groupIcon texture, heal groupIcon/groupFrame hidden) | IN-GAME | 771 passed, 0 failed; user report 2026-12-18 "tested reloaded looks good" | pass | 2026-12-18 |
| R3 | tooltip: name, group + New! n/5 or Lv n, description | test_games_ui survivor card test (tooltipLines of new, owned, heal) | IN-GAME | 771 passed, 0 failed; user report 2026-12-18 "tested reloaded looks good" | pass | 2026-12-18 |
| R4 | CardLayout 1..5 no overlap, 4 px edge, 2 px gaps, centred | test_games_ui "survivor level-up cards: 1..5 cards and their faces never overlap" | OFFLINE | 771 passed, 0 failed | pass | 2026-12-18 |
| R5 | group icons in ICONS, distinct from ability icons, exist in game | grep: not among Survivor items; all three already used by other GuildGames views | IN-GAME | group icons shown on the cards; user report 2026-12-18 "tested reloaded looks good" | pass | 2026-12-18 |
| RF1 | long / German names truncate in one line | SetWordWrap(false) + fixed rect | IN-GAME | names shrink to fit (FitText 0.7); user report 2026-12-18 "looks good" after the shrink; German client not checked | pass (English) | 2026-12-18 |
| RF2 | 1-2 cards stay centred | layout test centring check | OFFLINE | 771 passed, 0 failed | pass | 2026-12-18 |
| RF3 | queued level-ups refresh cards and tooltip | tooltipLines rebuilt in showCards, OnEnter re-run under the mouse | READ-ONLY | UI/SurvivorArena.lua showCards | in-game open | 2026-12-18 |
| RF4 | Heal card | test_games_ui survivor card test (2 tooltip lines, no group icon) | OFFLINE | 771 passed, 0 failed | pass | 2026-12-18 |
| RF5 | balance shift | tools/survivor_balance.lua before/after | OFFLINE | evidence/bots-before.txt, evidence/bots-after.txt (weapon-first 0.947 -> 1.061) | shift accepted by user | 2026-12-18 |

## In-game checklist (things only the user can do)
- [x] /reload, Games tab -> Survivor, start a run (stake 0 is fine). At the first level-up: up to 5 cards in one row, centred, none overlapping each other, the title or the arena edge.
- [x] Each card: ability icon, name on one line ("..." if long), small group icon with a coloured frame under it. No level, slot or description text on the card.
- [x] Hover a card: tooltip with the full name, a coloured line "Attack  New! 3/5" (or "Lv 2" for an owned one), and the description. Click takes it.
- [ ] With several level-ups queued: the next set of cards shows new icons/names, and the tooltip under the mouse shows the new card.
- [ ] Optional: `/ggd anim` (dev build) reports no missing icon; German client: names cut cleanly.

## Accepted gaps
- RF1 (German client) and RF3 (queued level-ups): accepted by the user on 2026-12-18 with the release request ("commit push release").
- RF5: balance shift (best play 1.061 return per stake) accepted by the user on 2026-12-18, to revisit later.
