# Guild-only sync

Status: released, two-member check open | Since version: 1.0.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
GuildGames talks to other members only over the guild channel: it never whispers, and it ignores addon whispers. One
answer on the guild channel serves every member who is behind, and members who just logged out no longer cause
"no player named" messages. GuildGames 1.0 cannot sync with 0.x: everyone has to update.

## How to use
- Nothing to do. `/gg version` shows protocol 2.0; `/gg trace` shows only GUILD lines.

## How it works
- Data (SavedVariables): unchanged (schema 4).
- Messages: protocol 2.0, the same HELLO / WANTG / GAMES, all on GUILD; WANTG has no `via` any more
  ([docs/protocol.md](../../docs/protocol.md)).
- Modules: `Core/Net/Communication.lua` (channel option `guildOnly`), `Core/Net/Sync.lua` (`environment.guildOnly`),
  LibGuildSync MINOR 8 does the rest (requests and answers on GUILD, coalesced login replies, the gate).

## Localization
No new string; the existing update notices are used.

## Limits and known issues
- Hard cut: 0.x and 1.0 members do not see each other's results until both run 1.0.
- An arena stake open at the cut comes back after the challenge expires (24 h + 24 h grace); if the opponent's accept
  turns up later, the fight counts once and the refund is undone.

## Text for the 1.0.0 release notes
GuildGames now talks to your guild only over the guild channel, with no more hidden whispers between players.
Everyone in the guild has to update: GuildGames 1.0 and older versions can no longer exchange results, and both sides
show a notice. An arena challenge that is still open when you update gets its stake back after it expires (two days at
most); if the other player had already accepted it, the fight still counts once they update.

## Changelog line
- Guild-only sync: every message on the guild channel, nothing whispered (protocol 2.0, hard cut).
