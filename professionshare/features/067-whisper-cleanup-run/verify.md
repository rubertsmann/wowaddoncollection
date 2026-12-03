# 067 Whisper cleanup run: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> professionshare 481 passed, 0 failed; guildgames 295 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> professionshare 482 passed, 0 failed; guildgames 296 passed, 0 failed; libguildsync 51 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | inventory before deleting | log.md entry "T1 inventory", accepted by the user | READ-ONLY | log.md 2026-12-03 17:54 / 18:02 | pass | 2026-12-03 |
| R2 | removals gone, keeps named for chat/mail | test_no_sync_whispers (both addons): code words, and comment/locale phrases, `Utility.WhisperTarget` | OFFLINE | 482 / 296 passed | pass | 2026-12-03 |
| R3 | source tests cover comments and locale strings | test_no_sync_whispers "no comment or locale string describes sync by whisper"; a planted `-- answers by whisper` in guildgames Init.lua made it fail (then removed) | OFFLINE | "295 passed, 1 failed" with the plant, 296 passed without | pass | 2026-12-03 |
| R4 | whisper-only dead code / saved fields | grep: no whisper-only helper, option or saved field left; no schema change | READ-ONLY | grep in log.md | pass | 2026-12-03 |
| R5 | docs: guild-only current, whispers as history | professionshare docs/protocol.md (gate, sections 6/8/12/14/15/16 marked "until 2.11"), review/*.md history banner, library README | READ-ONLY | git diff | pass | 2026-12-03 |
| R6 | suites, library, comment audit, zips | three suites green; `luajit tools/comment-audit.lua --summary professionshare guildgames` -> 0 findings both; zips: no shipped file added or removed, built at the next release | OFFLINE (zips READ-ONLY) | "0 findings" x2 | pass | 2026-12-03 |
| R7 | no behaviour change | test_traffic before and after: "sent 216 chunks, read 4320 (GUILD=216; CATALOG=69 HELLO=41 OPUSH=18 SNAP=42 WANT=40 WANTCAT=6)" identical | OFFLINE | both runs | pass | 2026-12-03 |
| RF1 | helper still used by Whisper button / mail | `ShortName` is the library alias of the same function; test_short_name, test_load, test_craft_whisper, test_forever_names | OFFLINE | 482 passed | pass | 2026-12-03 |
| RF2 | renamed helper used elsewhere | grep: no `WhisperTarget` call left in either addon (guildgames never used it); source test pins it | OFFLINE | 296 passed | pass | 2026-12-03 |
| RF3 | docs still saying sync whispers | grep of docs: whisper only in history lines, chat-whisper features and the library's non-guildOnly mode | READ-ONLY | grep output this session | pass | 2026-12-03 |

## In-game checklist (things only the user can do)
- [ ] `/reload`, Recipes tab: click a crafter name -> the chat whisper opens addressed to the short name (as before).
- [ ] Mail compose to a same-realm member: the recipient field holds the name without realm (as before).
- [ ] `/ps debug` trace after a login: WANT lines read `names=...` without `via=`.

## Accepted gaps
- none
