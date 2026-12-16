# 137 Request icon in the recipe detail panel: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 661 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 661 passed, 0 failed (the request row test was extended, not added)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | 22 px icon, tooltip, disabled reason | layout width offline (`buy list: the detail request row (request icon) stays inside the panel and nothing overlaps, with and without the buy icons`); tooltip and greying: in-game checklist 2-3 | OFFLINE (size) / NOT-VERIFIED (look) | 661 passed, 0 failed | size pass, look open | 2026-12-16 |
| R2 | row from the layout, no overlap, gaps, panel edge | `buy list: the detail request row (request icon) stays inside the panel and nothing overlaps, with and without the buy icons`: each control >= 4 px from its left neighbour, last icon <= 300 px, both states | OFFLINE | 661 passed, 0 failed | pass | 2026-12-16 |
| R3 | note box gets the freed width | same test: note >= 200 px without, >= 150 px with buy icons (222 / 166) | OFFLINE | 661 passed, 0 failed | pass | 2026-12-16 |
| R4 | click behaviour unchanged | the OnClick body is the old button's callback, unchanged (`UI/Window.lua`, detail panel build); checklist 4 | READ-ONLY | code read | open | 2026-12-16 |
| RF1 | without Auctionator: no gap or overlap | `buy list: the detail request row (request icon) stays inside the panel and nothing overlaps, with and without the buy icons` (false state) + checklist 1 | OFFLINE / NOT-VERIFIED (look) | 661 passed, 0 failed | pass offline | 2026-12-16 |
| RF2 | disabled icon still shows its tooltip | `SetMotionScriptsWhileDisabled(true)` as on the buy icons; checklist 3 | READ-ONLY | code read | open | 2026-12-16 |
| RF3 | sharing not accepted: click asks first | `UI.RequireSharing()` kept as the first check in OnClick | READ-ONLY | code read | open | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] 1. `/reload`, Recipes tab, select a recipe someone knows. Bottom of the detail panel: quantity box, a long note
  box, then the crate icon (with Auctionator: crate, coin, linen). Nothing touches, the last icon is inside the panel.
- [ ] 2. Hover the crate: "Anfragen" / "Request" and "Eine Bestellung über 1x dieses Rezept an die Gilde stellen";
  set the quantity to 3, hover again: 3x.
- [ ] 3. Select a recipe nobody knows (Show: not learned): the crate is grey, a click does nothing, the hover still
  shows the tooltip with the red line "Niemand in der Gilde kennt dieses Rezept."
- [ ] 4. Type a note, click the crate: the Orders tab opens with the new order, chat prints "... angefragt", and back
  on Recipes the boxes are reset (1, empty note).

## Accepted gaps
- none yet

## Sign-off
The user looked at 133-137 together in game on 2026-12-16 ("looks good and better") and released them in 2.11.0. Rows still marked NOT-VERIFIED or READ-ONLY above were not checked one by one; the user accepted them with that sign-off.
