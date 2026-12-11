# 108 Companion wounds between duels: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 557 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 568 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Keeps its share after an NPC duel with a winner, not without | test_wounds "after the duel each fighter keeps its share"; test_load "wounds show in every view" (no-winner end) | OFFLINE | 568 passed, 0 failed | pass | 2026-12-11 |
| R2 | Starts at its share, at least 1 | test_wounds "set, rounding, fainting", "an NPC duel starts at the stored share"; test_load (startHealth from the pick) | OFFLINE | same run | pass | 2026-12-11 |
| R3 | Fainted cannot be picked; icon greys with the reason | test_wounds "fainted refusals"; test_load (icon grey "fainted", StartNpc refuses, pick leaves them out, Toggle refuses) | OFFLINE | same run | pass | 2026-12-11 |
| R4 | 25%/h only with needs ok; resting by frozen needs; fainted no | test_wounds "recovery 25%/h", "the needs tick settles the recovery" | OFFLINE | same run | pass | 2026-12-11 |
| R5 | Guild duels and arena unaffected | test_wounds "a guild duel at full"; READ-ONLY: only DuelPick sets `startHealth`, only for `session.npc` | OFFLINE | same run | pass | 2026-12-11 |
| R6 | Local only | READ-ONLY: `startHealth` and `myUids` stay on the session, the team message is unchanged (`DuelRemote` sends `f` only) | READ-ONLY | code | - | 2026-12-11 |
| R7 | Pet view ring | test_pet_view layout (ring clear of portrait and gauges); test_load (ring shown when wounded); look in game | NOT-VERIFIED | needs the in-game check | - | |
| R8 | Companion view Health bar + tooltip | test_load (bar shown, "64%", "+25%/h", hidden at full); look in game | NOT-VERIFIED | needs the in-game check | - | |
| R9 | Abilities view bar + portrait tooltip | test_load (bar shown); AbilitiesView.Layout overlap test; look in game | NOT-VERIFIED | needs the in-game check | - | |
| R10 | Collection rows, team pick rows, fainted badge | test_load (pick); look in game | NOT-VERIFIED | needs the in-game check | - | |
| R11 | Shared tooltip bar + line | test_load ("Health 64% · +25%/h", "Fainted: heal it at an innkeeper"); look in game | NOT-VERIFIED | needs the in-game check | - | |
| R12 | Layout without overlap | test_pet_view; test_load "companion view rows do not overlap"; abilities overlap test | OFFLINE | same run | pass | 2026-12-11 |
| R13 | Offline tests | tests/test_wounds.lua (9 tests) + 2 test_load tests | OFFLINE | same run | pass | 2026-12-11 |
| RF1 | Maximum grows: share holds | test_wounds StartHealth(40, 200) | OFFLINE | same run | pass | 2026-12-11 |
| RF2 | Released / missing uid skipped | test_wounds AfterDuel with a released uid | OFFLINE | same run | pass | 2026-12-11 |
| RF3 | Guild duel with a wounded companion: 100% | test_wounds "a guild duel at full" | OFFLINE | same run | pass | 2026-12-11 |
| RF4 | Combat or /reload mid-duel stores nothing | test_load (end without a winner keeps the share); a /reload drops the session | OFFLINE | same run | pass | 2026-12-11 |
| RF5 | All fainted: icon says why, no empty pick | test_load (grey "fainted", StartNpc refuses) | OFFLINE | same run | pass | 2026-12-11 |
| RF6 | Paused mid-hour, no catch-up | test_wounds recovery test | OFFLINE | same run | pass | 2026-12-11 |
| RF7 | Small pet view size, long names | layout tests at the shipped sizes; long names use FitText; look in game at the smallest pet view scale | NOT-VERIFIED | needs the in-game check | - | |

## In-game checklist (things only the user can do)
Restart the game first (new file and texture). `/console scriptErrors 1`.
- [ ] `/ggd wounds random`: the round pet view shows a thin coloured ring between the portrait and the care gauges, nothing overlaps; the last companion is fainted.
- [ ] Companion view: a Health bar under the four need bars, with two marks; its tooltip says "+25%/h" (or "paused: a need is low"); hearts row, bars and stat icons do not touch.
- [ ] Abilities view: a thin bar under the type, weakness and resistance row; hovering the portrait shows the companion tooltip with a bar and "Health NN% · +25%/h".
- [ ] Collection list (caught): a thin bar under each wounded name; the fainted one greyed with a red badge.
- [ ] `/ggd wounds set 1 0` for every companion, target a friendly NPC: the duel icon is greyed, its tooltip says "Your companions need rest at an innkeeper."
- [ ] `/ggd wounds set 1 50`, start an NPC duel: the team pick shows bars, the fainted ones greyed and not clickable; in the fight the first companion starts at about half health.
- [ ] Finish that duel (win or lose): `/ggd wounds` lists the health it ended with; a guild duel afterwards starts at full health.
- [ ] `/ggd wounds heal`: every bar and the ring go away.

## Accepted gaps
- R6 (READ-ONLY) and the in-game rows R7-R11, RF7: confirmed by the user on 2026-12-11 ("108 confirmed"), after the 109 run that showed the bars and healing.
