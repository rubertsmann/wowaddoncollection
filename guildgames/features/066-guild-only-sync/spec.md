# 066 Guild-only sync: spec

- Status: verifying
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
- R5: No announcement release (same as ProfessionShare 2.0.0): the 1.0.0 player notes say that everyone has to update and
  that 0.x and 1.0 do not sync.
- R6: Arena challenges, wagers and bets in flight at the cut (between a 0.x and a 1.0 member) keep today's rules: an
  unanswered stake comes back once after the challenge expires (24 h + 24 h grace), an accept that turns up later still
  counts once and undoes the refund. The 1.0.0 notes say so; nothing is paid out twice or lost. Pinned by a test of the
  stake states when the opponent's record stops. (Gifts are local, never synced: not affected.)
- R7: (moved) The sync status light is not part of 066; it follows in its own feature once ProfessionShare's light has
  been checked in game.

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
- [x] T1 (S): measure GAMES record sizes on a live save file (R4). Verify: numbers in log.md.
- [x] T2 (S): ~~announcement release~~ dropped (R5 decision); the 1.0.0 notes carry the message.
- [x] T3 (S): `guildOnly`, protocol 2.0, gate (R1, R2). Verify: offline (no WHISPER sent or accepted; 1.x peer rejected with the notice).
- [x] T4 (S): in-flight arena, wagers and gifts at the cut (R6). Verify: offline test of the stake states.
- [x] T5 (S): code free of sync whispers + source test (R3). Verify: offline.
- [ ] T6 (S): docs (protocol.md, README, CHANGELOG done; RELEASE_NOTES at release), release 1.0.0 when the user asks.
- [ ] T7 (S): two members on 1.0.0 and one on 0.x in game. Verify: MULTI-CLIENT (needs the user + a second member).

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a challenge or stake open between a 0.x and a 1.0 member at the cut -> resolved or refunded as the notes say, never paid twice. Pinned by: T4.
2. RF2: GuildGames loaded with an older LibGuildSync copy from ProfessionShare (or the other way round) -> the newest copy wins; `guildOnly` is respected by both. Pinned by: T3 (library upgrade test).
3. RF3: ProfessionShare on 2.0 and GuildGames still on 0.x on the same client -> each addon keeps its own channel behaviour (the option is per channel). Pinned by: T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: major bump 1 -> 2 (WHISPER no longer accepted); hard cut, no announcement release.
- [x] Stored data: schema unchanged.
- [x] Trust model: stricter: GUILD only.
- [x] Localization: no new string (the update notice exists already).
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] Tests: test_no_sync_whispers.lua; stake-state test in test_arena.lua; library option per channel (libguildsync test_channel).
- [x] Docs: protocol.md, README, CHANGELOG, doc.md; RELEASE_NOTES at release.

## Decisions (user answers and design choices, newest last)
- 2026-12-01: GuildGames gets its own feature for removing the whispers, since it goes through the same channel (user).
- 2026-12-01: same approach as ProfessionShare: hard cut with an announcement, whisper logic stays in the shared library,
  none in the addon code (user, for ProfessionShare; applied here by claude, to confirm).
- 2026-12-01: starts after ProfessionShare 065 ships the library option (claude).

- 2026-12-03: open questions decided by claude with the plan defaults (the user said "continue" instead of answering):
  no announcement release (as ProfessionShare 2.0.0); open stakes keep the existing expiry refund and late-accept rule
  (no new code, pinned by a test); no status light in 066. Any of them can be reversed before the 1.0.0 release.
- 2026-12-03: R4 measured on the live save file: largest GAMES record 6 messages, so no record split.

## Open questions
- none (release date: when the user asks for 1.0.0)
