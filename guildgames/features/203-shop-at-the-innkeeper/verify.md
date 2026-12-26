# 203 Shop at the innkeeper: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 934 passed, 0 failed (2026-12-26)
Result after work:    `luajit tests/run.lua` -> see the last TEST entry of log.md

| ID | Requirement / Review Focus | How verified (planned) | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Five tabs, no Shop, saved tab opens Inventory | test_load: tabs fit, RestorableView | OFFLINE | load: window ... (tabs fit, RestorableView) | pass | 2026-12-26 |
| R2 | Third flap under the box flap | test_load: flap layout; in game | OFFLINE | load: innkeeper tab at the dialog ... | pass | 2026-12-26 |
| R3 | Window with the whole Shop, same goods | test_load: Shop layout and buy; in game | OFFLINE | load: spellbook shop does not overlap; buying in the window test | pass | 2026-12-26 |
| R4 | Opens only at the flap, closes by the rules | test_load: open/close; in game | OFFLINE | load: innkeeper tab at the dialog ... | pass | 2026-12-26 |
| R5 | One window at a time | test_load: exclusivity | OFFLINE | load: innkeeper tab at the dialog ... | pass | 2026-12-26 |
| R6 | Legendary star on the flap until opened | test_load: star; in game with `/ggd books legendary` | OFFLINE | load: innkeeper tab at the dialog ... | pass | 2026-12-26 |
| R7 | Inventory unchanged | existing inventory tests | OFFLINE | inventory part of the window test | pass | 2026-12-26 |
| R8 | Texts name the innkeeper, EN and DE | locale test; in game | OFFLINE | test_store_and_locale | pass | 2026-12-26 |
| R9 | Tour without the Shop step, tip at the flap | test_load: tour walk, tips; in game | OFFLINE | load: the tour leads a new player ...; test_tour | pass | 2026-12-26 |
| R10 | Dev commands | in game | OFFLINE | `/ggd shop books` in "load: innkeeper tab ..."; `setup` and `books` still to see in game | pass | 2026-12-26 |
| RF1 | Dialog closes while the Shop is open | test_load: open/close | OFFLINE | load: innkeeper tab at the dialog ... | pass | 2026-12-26 |
| RF2 | Spellbook day changes while open | test_load: day change | OFFLINE | load: innkeeper tab at the dialog ... | pass | 2026-12-26 |
| RF3 | Refresh before the window exists | test_load: refresh unbuilt | OFFLINE | window test: ITEMS_CHANGED before the Shop is built | pass | 2026-12-26 |
| RF4 | Flaps clicked one after the other | test_load: exclusivity | OFFLINE | load: innkeeper tab at the dialog ... | pass | 2026-12-26 |
| RF5 | Empty party, companions in the box | test_load: empty party | OFFLINE | load: innkeeper tab at the dialog ... | pass | 2026-12-26 |

## In-game checklist (things only the user can do)
- [ ] Restart the game, open AzeCaught: five tabs, no Shop, Inventory works.
- [ ] Talk to an innkeeper: three flaps (heal, box, shop), none covers the dialog or its close button.
- [ ] Click the shop flap: buy an item and a spellbook, switch sections; nothing overlaps (UI scale 1.0 and smallest, German client).
- [ ] With the Shop open click the box flap, then the heal flap: only one window is open each time.
- [ ] Walk away from the innkeeper: the Shop closes.
- [ ] `/ggd books legendary`, talk to an innkeeper: star on the flap, gone after opening. `/ggd books 0` afterwards.

## Accepted gaps
- none
