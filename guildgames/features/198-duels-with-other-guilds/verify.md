# 198 Duels with other guilds: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: not recorded
Result after work:    `luajit tests/run.lua` -> 924 passed, 0 failed (2026-12-26 14:11, one process per test file)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Asked once, off until yes | store: "off until answered..."; channel: "nothing is joined or sent until..."; load test | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| R2 | Off: no join, no send, nothing read | channel: "nothing is joined or sent until the player says yes" | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| R3 | Presence on channel, duel by whisper | channel: "two guilds hear each other, a whole duel by whisper..." (in-memory network, not the client) | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass offline since the fix of 2026-12-26 (the first in-game run showed that nothing left the channel; the test's network now serves only channels the library's driver serves). In game (14:14, `/ggd testall`: 36 passed, 0 failed, 1 skipped): channel joined, own channel message and own whisper arrived; between two players: T1 open | 2026-12-26 |
| R4 | Button at opted-in outsiders, guild duel rules | load: "a player of another guild: the button asks, invites and pays" | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| R5 | Invite window: guild, Accept / Decline / Block | same load test, plus the layout test of the invite window | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| R6 | Invite limits, ignore list | rules: "one window for all strangers..."; channel: "a declined player waits..." | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| R7 | Block list, unblock in options | rules: "the block list is saved..."; options tests | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| R8 | First win of the day pays 20 AzeCoin | rules: "the first win of a day pays once, a surrender never" | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| R9 | Opponents list with last teams | rules: "the opponents survive a login with both teams" | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| R10 | Works without a guild | channel tests with one side without a guild | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| R11 | Guild features and guild duels unchanged | test_no_sync_whispers, duel_ suites, libguildsync suite | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| R12 | Spammer muted locally for 15 minutes, normal duel never muted | rules: "a flooding player is muted for a while, my opponent never" | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| R13 | Option hides other players' nicknames everywhere in duels | rules: "its nickname follows the option, mine always shows" | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| RF1 | One name per stranger, never a guild member's or mine | test_outside_channel (stranger who shares a first name) | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass offline; the surname as second value is T1 | 2026-12-26 |
| RF2 | Flood, garbage, wrong name | rules: flood test; channel: "...muted players are not heard; a duel message on the public channel is dropped" | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| RF3 | Two endpoints, crossed invites | channel: "a guild invite replaces a stranger's waiting invite" | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| RF4 | Opponent logs out | channel: "an offline opponent ends the duel and the client's error line is hidden" | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass offline; the real line is T1 | 2026-12-26 |
| RF5 | Send budget with many players | `tests/test_outside_crowd.lua` (50 to 5000 simulated players) | OFFLINE | 7 to 9 messages a minute sent of about 54 possible, guild messages never wait, invite and duel get through | pass; how the server itself throttles a full channel is unknown | 2026-12-26 |
| RF6 | Strangers' text shown safely | rules: "a stranger's creature gets my name for it" | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |
| RF7 | Channel taken over or full: whisper fallback | channel: "without the hidden channel the question and the answer go by whisper" | OFFLINE | `GG_TEST=outside`: 17 passed; `test_load`: 36 passed | pass | 2026-12-26 |

## In-game checklist (things only the user can do)
- [ ] (`/ggd testall` done 2026-12-26 14:14: 36 passed, 0 failed, 1 skipped; the three `testinvite` rounds by hand are open) Alone, on the dev build: `/ggd testoutside` (channel joined, own message back, own whisper back), `/ggd testinvite`
  three times (Accept and play a duel against the bot, Decline, Block), `/ggd testall`; then `/reload`, so the results
  ("selftest" lines) are in the saved journal. The invented player's messages stay in this client: this does not replace T1
- [ ] T1 probe with a second client in another guild, both on the dev build, both said yes to the question:
  1. `/reload` on both, wait 20 s, target each other, `/ggd duel outside`: "hidden channel no. N", "own message came
     back: true" (after about a minute), and both name parts of the target
  2. `/ggd duel outside send` on one: note which of CHANNEL, WHISPER, SAY, YELL the other prints as "arrived"
  3. the same in combat, and in a dungeon group; then whisper-probe a player who just logged out
- [ ] Full duel between two guilds, and one with a player without a guild
- [ ] In one dungeon group: one player enters combat, the duel pauses and goes on
- [ ] `/reload` and logout mid-duel; opt-out and Block mid-duel
- [ ] Join or leave a guild during a session
- [ ] Prompt, invite window and options in German and English: nothing overlaps

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
