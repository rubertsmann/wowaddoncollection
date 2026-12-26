# 197 Boss moves that prepare and combine: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: 887 passed, 0 failed. After stage 1: every test file passed, run in parts (see log.md).
After all stages: 960 passed, 0 failed (plus the Survivor balance test).

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1, R3 | 27 moves pay off at their moment and not before | `test_duel_effects` | OFFLINE | suite | pass | 2026-12-26 |
| R4 | ids, books, learner types unchanged | `test_boss_signatures`, `test_duel_catalog`, `boss_move_data.py --check` | OFFLINE | suite | pass | 2026-12-26 |
| R5 | new state is in the checksum | `test_duel_effects` (checksum) | OFFLINE | suite | pass | 2026-12-26 |
| R6 | gold card plate, tooltip line, journal lines | journal and plans: `test_duel_effects`; the look: in game | NOT-VERIFIED | needs the user | | |
| R7 | the bot waits for the moment | `test_duel_effects`; bot against its old self: 60% of 8100 fights | OFFLINE | log.md | pass | 2026-12-26 |
| R8 | 25-75% with a partner move; no runaway pair on average | `test_duel_balance` | OFFLINE | suite | pass | 2026-12-26 |
| R9 | English and German | locale test | OFFLINE | suite | pass | 2026-12-26 |
| R1 | the 15 waiting moves do what their row says | `test_duel_waits` (one test per move) | OFFLINE | 21 passed, 0 failed | pass | 2026-12-26 |
| R4, R10 | assigned skills, books, shop slot | `test_boss_skill`, `test_dungeon_catch`, `test_book_shop` | OFFLINE | suite | pass | 2026-12-26 |
| R5 | waiting effects are in the checksum | `test_duel_waits` (checksum) | OFFLINE | suite | pass | 2026-12-26 |
| R6 | icons with turns, uses, hits; journal | `test_duel_waits` (plates and journal); the look: in game | NOT-VERIFIED | needs the user | | |
| RF1 | trap chain stops after one step | `test_duel_waits` (panic) | OFFLINE | suite | pass | 2026-12-26 |
| RF2, RF3 | holder leaves or faints, both down | `test_duel_waits` (jets, three at most) | OFFLINE | suite | pass | 2026-12-26 |
| RF4 | stuns always leave a turn between two | `test_duel_waits` (stun lock) | OFFLINE | suite | pass | 2026-12-26 |
| RF | two real clients agree | a duel between two guild members with a new move | NOT-VERIFIED | needs two players | | |

## In-game checklist (things only the user can do; restart the game first)
- [ ] `/ggd dungeon moves ragefire`: the first line says Headbutt, the last two an own move
- [ ] Give yourself the book (`/ggd duel book` with the id of Follow-through) and teach it to a humanoid companion that also has a damaging move, then `/ggd duel bot`:
      after a move that hit, Follow-through's card turns gold, its tooltip says "Now is its moment.", it hits twice and a waiting enemy loses health
- [ ] After Block the card is not gold, and it hits once
- [ ] The battle log has a readable line for each extra effect; no Lua error
- [ ] The first Ragefire boss is still beatable with a team of its level

## Accepted gaps
- none
