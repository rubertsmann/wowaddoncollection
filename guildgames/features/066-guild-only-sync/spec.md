# 066 Guild-only sync: spec

- Status: planned
- Created: 2026-12-01
- Target version: GuildGames 1.0.0 (protocol 2.0), after ProfessionShare 2.0.0 (professionshare feature 065)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | ProfessionShare counterpart: `professionshare/features/065-guild-only-sync-and-sync-status-button/spec.md`

## Goal
GuildGames syncs only on the guild channel: its own code sends and handles no whispers, using LibGuildSync's
`guildOnly` option built in ProfessionShare feature 065, as a hard cut announced beforehand.

## Why
GuildGames runs on the same LibGuildSync record-pull engine as ProfessionShare, so it has the same whispers and the same
failures: the HELLO reply after a login, the WANTG pull and the GAMES answer go by whisper, reach members who just
logged out ("no player named X", hidden since LibGuildSync MINOR 7) and multiply each change of a games record by the
number of members behind. Both addons share one send budget per player (0.9 messages per second).

## Today's whispers (all from the library engine; GuildGames' own code sends none)
| Message | Today | Guild-only |
|---|---|---|
| WANTG (record request) | whisper, GUILD only for tries 2 and 3 | GUILD from the first try |
| GAMES (record answer) | whisper back to whoever asked | GUILD, once per version per minute |
| HELLO reply to a login | whisper from every online member | coalesced GUILD HELLO, skipped when mine went out in the last 30 s |

## Requirements
- R1: GuildGames sets `guildOnly`: it sends nothing on WHISPER and its gate (`Core/Net/Guard.lua`) rejects inbound
  WHISPER.
- R2: Protocol major 1 -> 2 (hard cut): 1.x and 2.x GuildGames peers never exchange data; both sides show the existing
  one-time update notice.
- R3: GuildGames' own code contains no sync-whisper logic (comments, diagnostics, dev tools included); a source test over
  its Lua files outside `Libs/` pins it. The whisper logic stays in LibGuildSync.
- R4: Traffic measured like ProfessionShare 065 T1: GAMES record sizes from a live save file (median / largest messages),
  before and after, recorded in log.md. A GAMES record larger than about 10 messages gets its own follow-up decision
  (split the record, like the catalog in 065) before release.
- R5: Announcement before the cut: the GuildGames release before 1.0.0 says it in its player notes and once per session
  in chat, with the date the user sets (it may be the same date as ProfessionShare 2.0.0).
- R6: Arena, wagers and gifts that are in flight at the cut (a challenge or stake between a 0.x and a 1.0 member) are
  listed in the release notes as what happens to them; nothing is paid out twice or lost silently. Pinned by a test of
  the stake states when the opponent stops syncing.
- R7: GuildGames shows the same sync status button as ProfessionShare (shared view code in LibGuildSync, or its own copy of
  the pure status builder), if 065 R13-R18 proves useful. (Decision after 065 ships.)

## Non-goals
- No change to game rules, items, payouts or the saved-data schema.
- No custom chat channel (same reasoning as 065).

## Design
- `guildgames/Core/Net/Communication.lua` (changed): `guildOnly = true` in the channel options.
- `guildgames/Core/Base/Init.lua` (changed): `PROTOCOL_MAJOR = 2`, `PROTOCOL_MINOR = 0`.
- `guildgames/Core/Net/Guard.lua`, `Core/Net/Sync.lua` (changed): whisper comments and paths removed.
- `guildgames/tests/test_no_sync_whispers.lua` (new): source test (R3).
- Data shape change: none. Message shape change: protocol 2.0, same messages, GUILD only.
- Depends on: LibGuildSync MINOR 8 (`guildOnly`, from professionshare 065 T3/T4).

## Tasks
- [ ] T1 (S): measure GAMES record sizes on a live save file (R4). Verify: numbers in log.md.
- [ ] T2 (S): announcement release (R5). Verify: test_load + in game.
- [ ] T3 (S): `guildOnly`, protocol 2.0, gate (R1, R2). Verify: offline (no WHISPER sent or accepted; 1.x peer rejected with the notice).
- [ ] T4 (S): in-flight arena, wagers and gifts at the cut (R6). Verify: offline test of the stake states.
- [ ] T5 (S): code free of sync whispers + source test (R3). Verify: offline.
- [ ] T6 (S): docs (protocol.md, README, CHANGELOG, RELEASE_NOTES), release 1.0.0 on the announced date.
- [ ] T7 (S): two members on 1.0.0 and one on 0.x in game. Verify: MULTI-CLIENT (needs the user + a second member).

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a challenge or stake open between a 0.x and a 1.0 member at the cut -> resolved or refunded as the notes say, never paid twice. Pinned by: T4.
2. RF2: GuildGames loaded with an older LibGuildSync copy from ProfessionShare (or the other way round) -> the newest copy wins; `guildOnly` is respected by both. Pinned by: T3 (library upgrade test).
3. RF3: ProfessionShare on 2.0 and GuildGames still on 0.x on the same client -> each addon keeps its own channel behaviour (the option is per channel). Pinned by: T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [ ] Protocol: major bump 1 -> 2 (WHISPER no longer accepted); hard cut, announced by T2.
- [ ] Stored data: schema unchanged.
- [ ] Trust model: stricter: GUILD only.
- [ ] Localization: announcement text through the locale files with deDE.
- [ ] Load order: unchanged.
- [ ] Packaging: unchanged.
- [ ] Tests: test_no_sync_whispers.lua; stake-state test; library option per channel.
- [ ] Docs: protocol.md, README, CHANGELOG, RELEASE_NOTES, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-01: GuildGames gets its own feature for removing the whispers, since it goes through the same channel (user).
- 2026-12-01: same approach as ProfessionShare: hard cut with an announcement, whisper logic stays in the shared library,
  none in the addon code (user, for ProfessionShare; applied here by claude, to confirm).
- 2026-12-01: starts after ProfessionShare 065 ships the library option (claude).

## Open questions
- Same cut date as ProfessionShare 2.0.0, or later? (needs: user)
- What happens to open stakes and challenges at the cut: refund, or resolve on the first sync after the update? (needs: user)
- Should GuildGames get the sync status button too? (needs: user, after 065)
