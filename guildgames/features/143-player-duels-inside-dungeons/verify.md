# 143 Player duels inside dungeons: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 739 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 740 passed, 0 failed (libguildsync 52 passed; professionshare 661 passed)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | dungeon: button shows; raid, pvp, arena, scenario hide | test_duel_session "can invite: each fact off once..."; test_load "the duel button shows ready..." (party ready, raid hidden) | OFFLINE | 740 passed; mutation (range rule without the dungeon test) failed both | pass | 2026-12-16 |
| R2 | no range grey in a dungeon (far, unread range) | same two tests (party + inRange false / nil -> ready) | OFFLINE | 740 passed | pass | 2026-12-16 |
| R3 | receive side accepts in a dungeon | T1 read: `DuelRemote` `_onInvite` and `UI/DuelPrompt.lua` check no instance or range | READ-ONLY | log.md BUILD T1 | pass | 2026-12-16 |
| R4 | other gates stay | test_duel_session cases in a dungeon: combat, offline, version, open, guild, companions | OFFLINE | 740 passed | pass | 2026-12-16 |
| R5 | lockdown-refused DUEL send retried, not lost | libguildsync test_channel "a message type held on lockdown stays queued..."; test_load (GuildGames sets DUEL) | OFFLINE | 52 passed; mutation (no hold) failed it | pass | 2026-12-16 |
| R6 | opponent's fight seen in the group: pause / end "combat", never "left" | test_duel_pause "a pz the client holds back (dungeon lockdown) never ends as left..." | OFFLINE | 740 passed; mutations (no pause; no 5 s quiet) each failed it | pass | 2026-12-16 |
| RF1 | `InInstance()` nil (loading) -> open world rules | test_duel_session (instance nil, out of range -> "range") | OFFLINE | 740 passed | pass | 2026-12-16 |
| RF2 | send lockdown in a dungeon -> no loss by "left" | R5 + R6 offline; the client's real lockdown behaviour unknown | NOT-VERIFIED | needs T4 in a dungeon (user, two members) | | |
| RF3 | two instances of the same dungeon | the rule reads only my instance type, no distance or instance id | OFFLINE | test_duel_session (party, range nil -> ready) | pass | 2026-12-16 |
| T4 | two members in one dungeon, far apart, start to end | in game | NOT-VERIFIED | needs the user and a second guild member | | |

## In-game checklist (things only the user can do)
- [ ] Deployed (dev copy), `/reload`. Two guild members with companions, same version, in one 5-player dungeon.
- [ ] Stand far apart (different rooms): target the other (party frame) -> the crossed swords are ready, not grey.
- [ ] Invite, accept, fight a few turns: the duel runs as outside.
- [ ] Mid-duel, one player pulls trash (the other stays out of combat): the other's view shows Paused at once; after
  the fight the duel goes on. The journal (SavedVariables, after a /reload) should show no "duel.left"; a "held: AddOnMessageLockdown"
  trace line is expected if the client refused the pz.
- [ ] In a raid (if possible): no crossed swords. In the open world: grey "range" past ~28 yards as before.
- [ ] Open question: raids too, or dungeons only (built)?

## Accepted gaps
- none yet
