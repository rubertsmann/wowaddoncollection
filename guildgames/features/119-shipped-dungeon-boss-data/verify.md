# 119 Shipped dungeon boss data: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> `610 passed, 0 failed`
Result after work:    `luajit tests/run.lua` -> `614 passed, 0 failed`

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Boss list per dungeon, order, ids, disagreements decided | generator check: every id on its dungeon's Wowhead zone list; Wowpedia Classic rows cross-checked; names read through | OFFLINE | `evidence/bosses.md` "Problems: none"; `19 dungeons, 172 bosses, 814 creatures, 0 problems` | pass | 2026-12-11 |
| R2 | Generator writes `DungeonData.lua` | `tools/dungeon_data.py` run; `dungeon data: bosses come in fighting order, names follow the client language with English as fallback` | OFFLINE | `614 passed, 0 failed` | pass | 2026-12-11 |
| R3 | Data guard | `dungeon data: every known dungeon has data, ...`, `dungeon data: every boss and trash creature can field, ...` | OFFLINE | `614 passed, 0 failed` | pass | 2026-12-11 |
| R4 | Model ids draw in this client (or SetCreature does) | `/ggd dungeon models` in game (user), journal read from SavedVariables | IN-GAME | `[caught.dungeon.models] models drawn: by display id 172/172, by npc id 25/172` (GuildGames-Dev.lua, 17:41) | pass: display ids needed | 2026-12-11 |
| RF1 | A boss that cannot field blocks the order | the guard asserts `CanField` for every boss and trash creature | OFFLINE | `614 passed, 0 failed` | pass | 2026-12-11 |
| RF2 | Same NPC in two wings | one list per instance id (Decisions); the guard rejects an npc twice in one dungeon | OFFLINE | `614 passed, 0 failed` | pass | 2026-12-11 |
| RF3 | A German name missing | the guard asserts deDE for every boss; `Dungeons.Name` falls back to enUS, then the key; broken data file test | OFFLINE | `614 passed, 0 failed` | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [x] Restart the game (a new file in the TOC), then `/ggd dungeon models`: about 140 s; expected `models drawn: by
  display id 172/172, by npc id N/172` and a `not drawn:` line per miss. Then `/reload` (writes the journal lines).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
