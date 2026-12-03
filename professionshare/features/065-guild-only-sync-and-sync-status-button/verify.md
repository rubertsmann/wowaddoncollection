# 065 Guild-only sync and sync status button: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 456 passed, 0 failed (libguildsync 43, guildgames 290)
Result after work:    `luajit tests/run.lua` -> 473 passed, 0 failed (libguildsync 51, guildgames 290)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | nothing sent or accepted on WHISPER | test_hardening "comm: every WHISPER is dropped ..."; test_traffic (no WHISPER chunk); test_whisper_target "addon messages never go out as whispers"; lib test_channel "guild-only: every inbound WHISPER ..." | OFFLINE | 473 passed | pass | 2026-12-03 |
| R2 | requests on GUILD, retry timing unchanged | lib test_sync "guild-only: a lost answer is asked again ..."; test_canon "retry: an unanswered WANT ..." | OFFLINE | 51 / 473 passed | pass | 2026-12-03 |
| R3 | answers on GUILD, 60 s dedup | lib test_sync "guild-only: requests, retries and answers go on GUILD"; test_canon "retry: a GUILD request is answered once per rev" | OFFLINE | | pass | 2026-12-03 |
| R4 | DROPA on GUILD with `to` | test_recipe_drops "recipe drops sync: ..." | OFFLINE | | pass | 2026-12-03 |
| R5 | OPUSH on GUILD with suppression | test_guild_only "opush: three holders ..." and "... newer state ..." | OFFLINE | | pass | 2026-12-03 |
| R6 | coalesced login reply | lib test_sync "guild-only: three logins in 10 s ...", "... skipped when my HELLO already went out ..." | OFFLINE | | pass | 2026-12-03 |
| R7 | traffic not worse than today | test_traffic | OFFLINE | "sent 216 chunks, read 4320 ... baseline sent 601, read 620" | pass | 2026-12-03 |
| R8 | addon code free of sync whispers | test_no_sync_whispers | OFFLINE | | pass | 2026-12-03 |
| R9 | protocol 3.0, 2.x rejected with notice | test_hardening "comm: every WHISPER ..." (2.11 chunk -> "older" notice), "two clients on different minors ..." | OFFLINE | | pass | 2026-12-03 |
| R10 | library option off by default | lib test_channel (Accept without option), guildgames suite | OFFLINE | guildgames 290 passed | pass | 2026-12-03 |
| R11 | announcement before the cut | deferred by the user (T2) | NOT-VERIFIED | | open | |
| R12 | 2.0.0 notes state the cut | RELEASE_NOTES.md 2.0.0 section | READ-ONLY | | written | 2026-12-03 |
| R13 | round button, coloured | test_load (window builds); in game: screenshot of each state | NOT-VERIFIED | needs the user | open | |
| R14 | tooltip lines, only non-zero | test_sync_status | OFFLINE | | pass | 2026-12-03 |
| R15 | state rules | test_sync_status "red for ...", "yellow while ...", "green ..." | OFFLINE | | pass | 2026-12-03 |
| R16 | click / shift-click / setting | in game | NOT-VERIFIED | needs the user | open | |
| R17 | tooltip refresh only while shown | READ-ONLY (UI/SyncStatusButton.lua OnUpdate: 1 s while hovered, 2 s colour while the window is shown) | READ-ONLY | | | 2026-12-03 |
| R18 | minimap summary line | in game | NOT-VERIFIED | needs the user | open | |
| R19 | SNAP without catalog | test_hardening "sync: SNAP stores a clean copy and a catalog in it is ignored ..."; test_traffic (SNAP 42 chunks for 40 records) | OFFLINE | | pass | 2026-12-03 |
| R20 | WANTCAT once | test_guild_only "catalog: the newcomer asks once ..." | OFFLINE | | pass | 2026-12-03 |
| R21 | CATALOG once, per-entry trust | test_guild_only "catalog: ..."; test_hardening (CATALOG entries checked one by one) | OFFLINE | | pass | 2026-12-03 |
| R22 | re-ask after 10 min | test_guild_only "catalog: an entry nobody answers ..." | OFFLINE | | pass | 2026-12-03 |
| R23 | digest range | test_guild_only "digest range: ... 150 orders ..." | OFFLINE | | pass | 2026-12-03 |
| R24 | "members differ" | lib test_sync "sync: status counts ..."; test_guild_only "status: a member whose digest ..." | OFFLINE | | pass | 2026-12-03 |
| R25 | stale reports converge | test_guild_only "stale reports: ..." | OFFLINE | | pass | 2026-12-03 |
| RF1 | login storm | lib test_sync "three logins in 10 s" | OFFLINE | | pass | 2026-12-03 |
| RF2 | duplicate pushes | test_guild_only opush tests | OFFLINE | | pass | 2026-12-03 |
| RF3 | 2.x peer / forged whisper | test_hardening "comm: every WHISPER ..." | OFFLINE | | pass | 2026-12-03 |
| RF4 | forged DROPA `to` | test_recipe_drops | OFFLINE | | pass | 2026-12-03 |
| RF5 | status with missing data | test_sync_status "grey when not started ...", "junk ..."; lib test_channel "an old or empty channel gives zeros" | OFFLINE | | pass | 2026-12-03 |
| RF6 | hostile CATALOG | test_hardening "... CATALOG entries are checked one by one" | OFFLINE | | pass | 2026-12-03 |
| RF7 | >100 orders | test_guild_only "digest range ..." | OFFLINE | | pass | 2026-12-03 |
| T13 | two members on 2.0.0 + one on 1.10.x | in game | NOT-VERIFIED | needs the user + a second member | open | |

## In-game checklist (things only the user can do)
- [ ] `/console scriptErrors 1`, `/reload`: the light appears right of the title; yellow for a few seconds, then green.
- [ ] Hover: lines appear and update every second; "Last HELLO sent ... ago" counts up.
- [ ] `/psd` Triggers "Sync button: fake given-up pull": red, tooltip "1 records given up"; again: back to normal.
- [ ] "fake send backlog": red after toggling (waiting 150 s), "Sending: 40 messages waiting ...".
- [ ] Click: Debug tab opens; shift-click: `/ps comm` output in the chat.
- [ ] Settings, Sync: untick "Show the sync status button": the light disappears, stays hidden after `/reload`.
- [ ] Minimap tooltip shows "Sync: in sync".
- [ ] Not in a guild (an alt): grey.
- [ ] T13: two members on 2.0.0 sync records, orders and drop answers; a third on 1.10.x gets the update notice and
  nothing else; no "no player named" line.

## Accepted gaps
- R11: the announcement release is deferred by the user (2026-12-03); decide before releasing 2.0.0.
