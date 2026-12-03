# 066 Guild-only sync: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 290 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 295 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | nothing sent on WHISPER, inbound WHISPER rejected | test_no_sync_whispers "built guild-only", "a WHISPER from a guild member is rejected"; test_games_sync (every logged send on GUILD); libguildsync test_channel "guild-only: every inbound WHISPER is rejected" | OFFLINE | 295 passed | pass | 2026-12-03 |
| R2 | protocol 2.0, 1.x refused with the notice | test_no_sync_whispers "a 1.x peer cannot sync"; test_load pins 2.0 | OFFLINE | 295 passed | pass | 2026-12-03 |
| R3 | no sync-whisper logic in the addon's own files | test_no_sync_whispers source scan | OFFLINE | 295 passed | pass | 2026-12-03 |
| R4 | GAMES sizes measured | scratch script on the live save | OFFLINE (counts) | log.md T1: median 3, largest 6 messages | pass | 2026-12-03 |
| R5 | 1.0.0 notes say everyone must update | RELEASE_NOTES at release | NOT-VERIFIED | written at release | - | |
| R6 | stakes at the cut: refunded once, late accept counts once | test_arena "a stake open across a sync cut ..." | OFFLINE | 295 passed | pass | 2026-12-03 |
| RF1 | stake between 0.x and 1.0 never paid twice | same as R6 | OFFLINE | 295 passed | pass | 2026-12-03 |
| RF2 | an older library copy from another addon | LibStub loads the newest MINOR; GuildGames 1.0 and ProfessionShare 2.0 both ship MINOR 8 | READ-ONLY | Libs/LibGuildSync link | - | 2026-12-03 |
| RF3 | ProfessionShare and GuildGames on one client with different options | libguildsync test_channel "guild-only ..." (a channel without the option next to one with it, one library) | OFFLINE | libguildsync suite | pass | 2026-12-03 |
| T7 | two 1.0 members sync, a 0.x member sees the update notice | in game | NOT-VERIFIED | needs the user and a second member | - | |

## In-game checklist (things only the user can do)
- [ ] `/reload` with the dev build: `/ggd version` says protocol 2.0, LibGuildSync minor 8.
- [ ] `/ggd trace 30` after a coin flip: HELLO, WANTG and GAMES lines only on GUILD, no "whisper" line. (dev save 2026-12-03: 334 entries, all GUILD; not proof yet: without a second member online the old build whispered nothing either)
- [ ] Two members on 1.0.0: a flip of one shows on the other's board within about a minute.
- [ ] A member on 0.x: both sides print the "older/newer GuildGames" notice once; no records cross.

## Accepted gaps
- none yet
