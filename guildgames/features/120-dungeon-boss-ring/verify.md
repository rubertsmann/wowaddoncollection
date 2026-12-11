# 120 Dungeon boss ring: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 618 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 622 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | ring, fly-in, closes on Escape / click outside / combat | test_dungeon_ring "opens with the bosses flying in..." | OFFLINE | 622 passed | pass | 2026-12-11 |
| R1 | the same in the client | in-game checklist 1-3 | IN-GAME (fly-in only) | user: "the animations look nice" | fly-in pass; closing open | 2026-12-11 |
| R2 | beaten / next / locked + tooltip | test_dungeon_ring "states", "tooltip ... English and German" | OFFLINE | 622 passed | pass | 2026-12-11 |
| R2 | looks right in game (glow, lock, check icons exist) | in-game checklist 2 | NOT-VERIFIED | needs the user | | |
| R3 | only the next boss answers a click | test_dungeon_ring (locked and beaten ignore, next prints) | OFFLINE | 622 passed | pass | 2026-12-11 |
| R4 | no overlap for 1..19 (to 25) | test_dungeon_ring "nothing overlaps" | OFFLINE | 622 passed | pass | 2026-12-11 |
| RF1 | combat while open closes it, no error | test (PLAYER_REGEN_DISABLED) + in game: pull a mob with it open | OFFLINE | 622 passed | pass (in game open) | 2026-12-11 |
| RF2 | a model that fails -> type icon, no empty circle | READ-ONLY: Portrait view gets a fallback icon (ModelView shows it until drawn) | READ-ONLY | UI/DungeonRing.lua slotAt | | |
| RF3 | close during the fly-in leaves no tween | test ("no tween left after the close") | OFFLINE | 622 passed | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [ ] 1. Restart the game (the TOC changed). In Ragefire Chasm (or any dungeon) click the bubble: 4 portraits fly in from the centre, clockwise from the top; the dungeon name and "0 / 4" in the centre.
- [ ] 2. The first boss glows gold; the others are dimmed with a lock icon. Hover: name, "Level 16 · Elite", the state line. No empty circles (a type icon stands in until a model loads).
- [ ] 3. Click the first boss: a chat line "Oggleflint is next. ..."; a locked one does nothing. Escape closes; click the bubble again, then click the dark screen beside the ring: it closes; open it and enter combat: it closes without an error.
- [ ] 4. Optional: Blackrock Depths or Spire (19 / 14 bosses): no portraits overlap.

## Accepted gaps
- none yet
