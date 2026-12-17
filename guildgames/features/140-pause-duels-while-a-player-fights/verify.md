# 140 Pause duels while a player fights: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 727 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 736 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Option toggle, default pause | test_load "combat pauses the duel: ..." (default pause, ToggleDuelCombat both ways) | OFFLINE | 736 passed | pass | 2026-12-16 |
| R2 | Invite carries `pz`, both follow it, prompt icon | test_duel_pause "the inviter's option rides on the invite and both follow it"; test_load "combat pauses the duel" (prompt icon shown/hidden) | OFFLINE | 736 passed | pass | 2026-12-16 |
| R3 | Combat -> pz, timers freeze, actions refused, paused box | test_duel_pause "combat with 2 s left freezes the turn", "pz pauses the opponent's client"; test_load "combat pauses the duel" (box, CanAct, button reason) | OFFLINE | 736 passed | pass | 2026-12-16 |
| R4 | Out of combat -> rs, timers go on with their seconds | test_duel_pause "combat with 2 s left ..." and "pz pauses ..., rs resumes it" | OFFLINE | 736 passed | pass | 2026-12-16 |
| R5 | 300 s paused in total -> end combat, no winner | test_duel_pause "300 s paused in total ends the duel"; "a lost rs ..." (limit on both clients) | OFFLINE | 736 passed | pass | 2026-12-16 |
| R6 | Lost pz/rs: repeat + `o` correction; no timer end while paused | test_duel_pause "a lost rs is fixed by the 10 s repeat, a lost pz too; never a timeout or left" | OFFLINE | 736 passed | pass | 2026-12-16 |
| R7 | NPC/bot/boss duels pause under my option; bot waits | test_duel_pause "a bot's answer waits for the pause and comes after it"; test_load "combat pauses the duel" (Start without pause = my option) | OFFLINE | 736 passed | pass | 2026-12-16 |
| R8 | Option end / invite without pz -> combat ends | test_load "combat pauses the duel" (end option: why combat); test_duel_pause "a duel without the rule ..." | OFFLINE | 736 passed | pass | 2026-12-16 |
| RF1 | Both in combat, one leaves -> still paused | test_duel_pause "both in combat, one leaves -> still paused" | OFFLINE | 736 passed | pass | 2026-12-16 |
| RF2 | rs lost -> repeat resumes, never timeout | test_duel_pause "a lost rs is fixed by the 10 s repeat" | OFFLINE | 736 passed | pass | 2026-12-16 |
| RF3 | 2 s left at pause -> 2 s after | test_duel_pause "combat with 2 s left freezes the turn" | OFFLINE | 736 passed | pass | 2026-12-16 |
| RF4 | Forged pz/rs from a third member dropped | test_duel_pause "pz pauses ...; garbage and strangers are dropped" (`not my opponent`, `o`/`pz` garbage) | OFFLINE | 736 passed | pass | 2026-12-16 |
| RF5 | Invitee's option differs -> both follow the invite | test_duel_pause "the inviter's option rides on the invite" (both directions) | OFFLINE | 736 passed | pass | 2026-12-16 |
| L1 | Paused box never overlaps, never covers the HUD | test_load "duel view does not overlap (... paused)" | OFFLINE | 736 passed | pass | 2026-12-16 |
| T1 | Can a GUILD addon message go out in combat (open world, dungeon)? | `/ggd duel probe on`, enter combat twice in the open world and twice in a dungeon | NOT-VERIFIED | needs the user's game (journal `duelDev.probe` lines) | open | |
| T7 | Two players: aggro mid-duel, leave combat, duel goes on | two guild members on the same build | NOT-VERIFIED | needs two players | open | |

## In-game checklist (things only the user can do)
- [ ] Probe (T1): `/ggd duel probe on`, pull a mob in the open world twice, then in a dungeon twice; expected: chat lines
  `send probe at combat start (...)` and `3 s into combat` with `sent` or a reason such as `AddOnMessageLockdown`.
  `/ggd duel probe off`.
- [ ] NPC duel: start a duel with an NPC, pull a mob mid-turn: the Paused box ("You are in combat.") shows between the
  plates, the ring's number stands, the buttons are grey with "The duel is paused: a player is in combat."; hover the
  box: the time left until it ends. Kill the mob: the box goes, the ring goes on with the same seconds.
- [ ] Give up while paused: the give-up dialog replaces the box; Give up ends the duel as a defeat.
- [ ] Options > AddOns > GuildGames AZEcaught: "In combat: pause duel" under the duel buttons (if the page is cut off,
  it waits for feature 141's scroll); click: "In combat: end duel"; an NPC duel then ends on combat (Duel cancelled).
- [ ] German (`/gg locale deDE`, `/reload`): "Im Kampf: Duell pausieren", "Pausiert", "Du bist im Kampf." fit.
- [ ] Two players (T7): A invites B (pause option on): B's prompt shows the pause icon. In the fight A pulls a mob:
  both see Paused ("<A> is in combat." on B). A leaves combat: both go on. Then both pull: the box stays until both
  are out.

## Accepted gaps
- none yet
