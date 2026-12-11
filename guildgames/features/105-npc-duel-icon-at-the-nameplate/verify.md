# 105 NPC duel icon at the nameplate: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 550 passed, 0 failed (09:35, after the 104 session settled)
Result after work:    `luajit tests/run.lua` -> 551 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Only non-attackable, alive NPCs, no instance, no open duel | test_npc_duels "the nameplate icon hides for attackable, unknown, dead, instance, open duel and off; greys with a reason" | OFFLINE | 551 passed, 0 failed | pass (rule); real client reads open | 2026-12-11 |
| R2 | Same place as the player icon (nameplate / target frame) | same `anchor()` and `DuelInvite.Layout` as the player path; test_load "boss duel UI runs" shows it on a stub plate | IN-GAME | user report 2026-12-11: works as expected | pass | 2026-12-11 |
| R3 | Greyed with a badge: range, combat, companion, busy, team | test_npc_duels rule rows; test_load "boss duel UI runs" (range grey) | OFFLINE | 551 passed | pass | 2026-12-11 |
| R4 | Tooltip: name + team/record/reward/reason | test_load "boss duel UI runs" (OnEnter: name, "Fights last…"); test_load "NPC duel tooltip lists…" | OFFLINE | 551 passed | pass | 2026-12-11 |
| R5 | Click starts the NPC duel | test_load "boss duel UI runs" (OnClick -> Duels.session.npc 4949, icon hides) | OFFLINE | 551 passed | pass | 2026-12-11 |
| R6 | Found once per targeting in range | test_load "boss duel UI runs" (0 from afar, 1 after two refreshes, 2 after re-targeting; NpcInfo read once) | OFFLINE | 551 passed | pass | 2026-12-11 |
| R7 | Dialog button removed | `UI/NpcDuelButton.lua` has no frames/events; grep finds no `NpcDuelButton.Update/Layout/FRAMES` | IN-GAME | user report 2026-12-11: works as expected | pass | 2026-12-11 |
| R8 | Offline tests | the two tests above | OFFLINE | 551 passed | pass | 2026-12-11 |
| R9 | Toggle (options, /gg caught duelicon, default on) | test_load "NPC duel tooltip lists the NPC's team and reward; the NPC icon setting"; "boss duel UI runs" (off hides, on shows) | OFFLINE | 551 passed | pass | 2026-12-11 |
| RF1 | Attackable unknown -> hidden | rule row `hostile = nil`; UI run "no icon when the client does not say" | OFFLINE | 551 passed | pass | 2026-12-11 |
| RF2 | Target switch NPC <-> guild member | `refreshNpc` returns false without an NPC and clears `button.npc`; Click checks `button.npc` first | IN-GAME | user report 2026-12-11: works as expected | pass | 2026-12-11 |
| RF3 | In combat: grey combat, not range | rule row `meInCombat` + no range read | OFFLINE | 551 passed | pass | 2026-12-11 |
| RF4 | Found not counted per refresh | UI run (two refreshes, count 1) | OFFLINE | 551 passed | pass | 2026-12-11 |
| RF5 | Duel open -> hidden, no second duel | rule row `duelOpen`; UI run "no icon while the duel is open" | OFFLINE | 551 passed | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [x] `/reload`, target a vendor or quest giver near you: crossed swords right of its nameplate (friendly plates off: right of the target frame); tooltip shows team, record, reward.
- [x] Walk ~30+ yards away: icon greys with the sprint badge; come back: ready again.
- [x] Target a hostile or neutral attackable mob: no icon.
- [x] Click the ready icon: the NPC duel starts; the icon is gone while it runs.
- [x] Open a gossip/vendor window: no duel button beside it any more.
- [x] Options > AddOns > GuildGames AZEcaught > Companion duels: "NPC duel icon: off" -> icon gone at once; `/gg caught duelicon on` -> back.
- [x] Target an NPC, then a guild member: the player icon and its tooltip (no NPC lines); back to the NPC: NPC tooltip.

## Accepted gaps
- none (in-game checklist reported passing by the user, 2026-12-11)
