# 103 Duel level and rarity scaling: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 530 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 535 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | rarity 1.0/1.05/1.1/1.2/1.3 everywhere | test_duel_level "rarity factors are a slight bonus" | OFFLINE | 535 passed | pass | 2026-12-11 |
| R2 | Arena.DuelLevel, garbage -> 1 | test_duel_level "the level of an untrained normal creature..." | OFFLINE | 535 passed | pass | 2026-12-11 |
| R3 | duel contexts show the duel level | test_duel_view_model (plate level/arenaLevel/tlevel), test_npc_duels (kept `dl`), test_load (NpcDuelButton.TooltipLines runs); views in game | OFFLINE + IN-GAME | 535 passed; user QA in game 2026-12-11: "looks good" | pass | 2026-12-11 |
| R4 | roster row shows duel level, TLevel stays | test_duel_level "roster rows and the catch view" (row.duelLevel); row text in game | OFFLINE + IN-GAME | 535 passed; user QA in game 2026-12-11: "looks good" | pass | 2026-12-11 |
| R5 | catch view duel level | test_duel_level "roster rows and the catch view" (view.duelLevel) | OFFLINE + IN-GAME | 535 passed; user QA in game 2026-12-11: "looks good" | pass | 2026-12-11 |
| R6 | TLevel and arena level keep their meaning | READ-ONLY: only fight contexts changed; guild board, info panel, arena XP untouched | READ-ONLY | diff | - | 2026-12-11 |
| R7 | "DLvl {n}" label, tooltip explains | test_store_and_locale (keys translated and used) | OFFLINE + IN-GAME | 535 passed; user QA in game 2026-12-11: "looks good" | pass | 2026-12-11 |
| R8 | no wire or engine change | READ-ONLY: no message or Duel/DuelMoves change in the diff | READ-ONLY | diff | - | 2026-12-11 |
| R9 | older versions refused | test_duel_remote "busy and version declines" (1.6.0 vs 1.5.0), test_team_arena "different versions..." | OFFLINE | 535 passed | pass | 2026-12-11 |
| R10 | no one-shot at the same level, any rarity; expected numbers | test_duel_level "same level never one-shots", "the expected numbers" | OFFLINE | 535 passed | pass | 2026-12-11 |
| RF1 | 1.5.0 refused; old snapshot shows a duel level | test_duel_remote, test_duel_level (686/505 -> 293) | OFFLINE | 535 passed | pass | 2026-12-11 |
| RF2 | 3-digit levels fit (plate, roster, slots) | in game | IN-GAME | user QA in game 2026-12-11: "looks good" | pass | 2026-12-11 |
| RF3 | old kept teams show no level | test_npc_duels (SanitizeLast without `dl`) | OFFLINE | 535 passed | pass | 2026-12-11 |
| RF4 | stored fights replay unchanged | existing arena replay tests unchanged and passing | OFFLINE | 535 passed | pass | 2026-12-11 |
| RF5 | world boss bars no longer "over" at low levels | test_duel_level (level-30 world boss bars) | OFFLINE | 535 passed | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [x] Start a duel (or `/ggd` dummy duel): the plate shows "DLvl N"; hover the name: DLvl with its explanation, Arena level, TLevel.
- [x] NPC dialog > hover the crossed swords: "DLvl low-high" and each creature "(DLvl N)".
- [x] Team picker: roster rows "Lv N atk/def/spd/vit" fit; slots and cards show "DLvl N"; hover shows the level lines.
- [x] AZEcaught > Abilities: the level label shows the duel level; hovering the name or the level shows the companion tooltip with Duel level, Arena level, TLevel.
- [x] Hover a companion anywhere (roster row, team slot, card, Companion view level line, companion model): the duel level lines show.
- [x] Collection > Caught: rows "DLvl N" then the TLevel icon; hover a creature model: "DLvl N" under Combat.
- [x] Collection > Duels: an old kept team shows no level; after a new NPC duel the rows show "DLvl N".
- [x] A world boss companion (e.g. Jaina) shows about Lv 124 instead of 293; no text overlap anywhere with 3 digits.

## Accepted gaps
- R6, R8: READ-ONLY (no executable check fits: they state what did not change); accepted by the user on 2026-12-11 with the in-game "looks good" and the request to finish.
