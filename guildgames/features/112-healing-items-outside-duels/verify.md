# 112 Healing items outside duels: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 573 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 577 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Draught heals 35% up to full; refused at full and on fainted | test_healing_items "a draught heals 35% up to full" | OFFLINE | 577 passed, 0 failed | pass | 2026-12-11 |
| R2 | Salts revive to 25%; refused on a standing companion | test_healing_items "salts revive a fainted companion" | OFFLINE | same run | pass | 2026-12-11 |
| R3 | Duel use unchanged | test_healing_items "refused while a duel runs ... the duel use is unchanged"; test_items "a battle item is only used by a duel"; test_duel unchanged | OFFLINE | same run | pass | 2026-12-11 |
| R4 | Shop texts say both uses; prices and group stay | test_items catalog guard (deDE), prices test | OFFLINE | same run | pass | 2026-12-11 |
| R5 | Books / Healing tabs, rows, click, greyed reasons, tab kept | test_load abilities layout (both tabs, 0 rows, with the dialog), test_load Healing tab use; look in game | IN-GAME | user in-game check | pass | 2026-12-11 |
| R6 | Bar update, sparks, sound, journal; used up only on heal | test_load (burst, result line, counts), test_healing_items (journal `wounds.item`); sound and look in game | IN-GAME | user in-game check | pass | 2026-12-11 |
| R7 | Refused during a running duel | test_healing_items "busy" | OFFLINE | same run | pass | 2026-12-11 |
| R8 | Offline tests | tests/test_healing_items.lua (4), test_load layout + use | OFFLINE | same run | pass | 2026-12-11 |
| RF1 | Full health / salts on a healthy companion: refused, kept | test_healing_items, test_load ("kept") | OFFLINE | same run | pass | 2026-12-11 |
| RF2 | A duel starts at the same moment | refusal through `Duels.Busy()` passed as `busy` (test_healing_items "busy") | OFFLINE | same run | pass | 2026-12-11 |
| RF3 | Arrows switch companions with the Healing page open | READ-ONLY: `Refresh` rebuilds `HealRows` from `Shown()` on every step; look in game | IN-GAME | user in-game check | pass | 2026-12-11 |
| RF4 | Books page still teaches | test_load abilities block (teach, learn, book used up) stays green; books back after the tab switch | OFFLINE | same run | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [x] `/reload`, `/ggd caught setup items` (3 of each item), `/ggd wounds random`, open the Abilities tab: two tabs "Books" and "Healing" over the bottom list, nothing overlaps.
- [x] Healing tab: Healing Draught and Smelling Salts rows with icon, name, short effect, count. A row that can't be used is greyed with a red mark; its tooltip says why.
- [x] Click the draught on a wounded companion: green sparks on the portrait, a sound, the health bar grows by 35%, the count drops, a green result line.
- [x] Arrows to a fainted companion (or `/ggd wounds set 1 0`): the draught is greyed ("has fainted"), salts work and bring it to 25%.
- [x] Switch to Books and back to another view and back: the chosen tab stays; Books still teaches.
- [x] Shop tooltip of both items names the use outside a duel.

## Accepted gaps
- none yet
