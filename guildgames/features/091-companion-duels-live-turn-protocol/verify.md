# 091 Companion duels: live turn protocol: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 419 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 448 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | DUEL message kinds and fields; inviter = side a | test_duel_remote "garbage messages are dropped with a reason", "remote vs remote over the loopback" | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| R2 | fight id, invite only from the named inviter within 30 s | test_duel_remote "an invite from someone else's name or an old invite is dropped" | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| R3 | different version declined | test_duel_remote "busy and version declines" | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| R4 | one duel at a time, busy declined | test_duel_remote "busy and version declines"; busy sources (Survivor/Dash/runner run, combat) in `Duels.Occupied` | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed; Occupied itself READ-ONLY | pass | 2026-12-10 |
| R5 | peer action through Duel.Apply; wrong turn/checksum/illegal -> desync both | test_duel_remote "a checksum mismatch ends the duel as desync on both", "a bad team ends the duel as desync" | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| R6 | timers, grace, void, reload, combat end | test_duel_session "a turn timeout loses, a pick timeout has no winner", "a local seat times out too, a silent remote seat voids after the grace", "an invite nobody answers expires"; test_duel_remote "an invite nobody answers expires on both sides without a message", "a silent opponent voids the duel, an offline one at once", "turn timeouts and forfeits reach the other side"; combat end: PLAYER_REGEN_DISABLED in Duels.lua | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed; the combat event itself: in-game Q5 | pass (combat: open) | 2026-12-10 |
| R7 | team sent once, sanitized per entry, mv checked | test_duel_session "an invite must be accepted by side b, then both pick"; test_duel_remote "garbage messages" (teams) | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| R8 | one message per action, team <= 2 KB | test_duel_remote "a 6-fighter team message stays under 2 KB encoded" (274 bytes) | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| R9 | PROTOCOL_MINOR 3, protocol.md section; older peers drop DUEL | test_load (minor 3); test_duel_remote "the sync engine hands DUEL to onDuel, and drops it as unknown without one"; docs/protocol.md | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| R10 | journal lines invite/start/end | two `/ggd duel watch` runs wrote `duel.start` and `duel.over` (invite/desync/left lines need a remote duel: 092) | IN-GAME | GuildGames-Dev.lua (SavedVariables) debug lines 2026-12-10 10:17:49-10:18:47 and 10:28:22-10:29:46 | pass (start/over) | 2026-12-10 |
| R11 | seats/controllers, input detached from the network | test_duel_session (scripted, local, bot seats), test_duel_remote (remote seat) | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| R12 | dev modes bot, both, watch, loop, loop in | test_load "/ggd duel both plays a duel to the end in chat, watch runs bot against bot, loop and loop in agree, nothing is sent"; in game: `watch` twice (ko at turn 33 and 47, no error) | OFFLINE (+ IN-GAME for watch) | `luajit tests/run.lua` -> 448 passed, 0 failed; GuildGames-Dev.lua (SavedVariables) debug lines 2026-12-10 10:17:49-10:18:47 and 10:28:22-10:29:46 | pass; in game bot/both/loop open | 2026-12-10 |
| RF1 | crossed invites keep the earlier | test_duel_remote "crossed invites keep the earlier one" | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| RF2 | third member's act dropped | test_duel_remote "a third member's message for my duel is dropped" | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| RF3 | duplicate act ignored | test_duel_remote "a repeated act is ignored, not applied twice" | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| RF4 | canonical names compared | every name goes through `Utility.CanonicalName` in DuelRemote (Parse, Invite, OnMessage); no realm-spelling test | READ-ONLY | code read | open (MULTI-CLIENT check with 092) | 2026-12-10 |
| RF5 | window closed mid-duel, duel goes on | pinned by 094 T6 | NOT-VERIFIED | needs the battle view (094) | open | 2026-12-10 |
| RF6 | submit for the other side/out of turn refused | test_duel_session "a submit for the other seat or out of turn is refused" | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |
| RF7 | both mode sends nothing, no guild needed | test_load duel smoke test (`sent == 0`) | OFFLINE | `luajit tests/run.lua` -> 448 passed, 0 failed | pass | 2026-12-10 |

## In-game checklist (things only the user can do)
Dev build (deploy done for this run), `/console scriptErrors 1`, at least one caught companion, out of combat.
- [x] Q1 (2026-12-10: two watch runs, ko at turn 33 and 47, no error in the log; chat lines seen by the user) `/ggd duel watch`: chat shows both teams, then one line per action about every 1.5 s, and ends with `over: winner ...`; no Lua error.
- [ ] Q2 `/ggd duel both`: `pick 1 2` for A and `pick 3` for B (any numbers), then answer the `[A]`/`[B]` prompts with `attack`, `block`, `guard`, `focus`, `switch <n>`, `replace <n>`; the fight ends with a winner; `block` twice in a row is refused (`repeat`).
- [ ] Q3 `/ggd duel bot`: I play A against the bot; waiting more than 60 s on my turn ends it with `over: winner B (timeout)`.
- [ ] Q4 `/ggd duel loop` and `/ggd duel loop in` (`accept`): same as bot, but over the in-memory channel; `over: winner ...` and no `desync`.
- [ ] Q5 start `/ggd duel bot`, then pull a mob: `over: no winner (combat)`.
- [x] Q6 (2026-12-10: duel.start and duel.over in GuildGames-Dev.lua) `/gg debug` (dev: `/ggd debug`) shows the `duel.start` and `duel.over` lines of these runs.
- [ ] Q7 `/ggd duel both`, then `/reload` mid-fight: no error after the reload, `/ggd duel status` says `no duel yet`.
- [ ] Q8 (two dev-build guild members, optional now, needed before 092 is done): nothing to invite with yet in the UI; covered by 092's check.

## Accepted gaps
- Q2-Q5, Q7 (bot, both, loop, combat end, reload in game): accepted by the user on 2026-12-10 ("i think it worked just fine - finish this up"); covered offline by test_load's duel smoke test and test_duel_session/test_duel_remote.
- RF4 (realm spellings, READ-ONLY): accepted by the user on 2026-12-10; checked with two real members in 092.
- RF5 (window closed mid-duel): accepted by the user on 2026-12-10; pinned by 094 T6.
