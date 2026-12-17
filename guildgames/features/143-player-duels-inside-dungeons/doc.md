# Player duels inside dungeons

Status: verifying | Since version: 1.14.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Guild members can start a companion duel with each other inside a 5-player dungeon, from anywhere in it: the
28-yard rule only holds in the open world. Raids, battlegrounds, arenas and scenarios still have no duel button.
When the client holds back a duel message during a dungeon fight, it goes out after the fight, and the other player's
client sees the fight on the group frame itself, so a duel never ends as "left" because of it.

## How to use
- UI: target the guild member (in a dungeon usually from the party frame) and click the crossed swords, as outside.
- Commands: none new.

## How it works
- Data (SavedVariables): no change.
- Messages: no change (protocol unchanged). The library holds DUEL chunks the client refuses with
  AddOnMessageLockdown and tries them again for up to 300 s (`holdOnLockdown`, LibGuildSync MINOR 11).
- Modules: `Core/Minigames/DuelSession.lua` (`CanInvite`: fact `instance`, dungeon rule), `UI/DuelInvite.lua`,
  `Core/Game/Api.lua` (`GroupMemberInCombat`), `Core/Game/Duels.lua` (`WatchOpponent` in the duel tick),
  `Core/Net/Communication.lua` (option), `libguildsync/LibGuildSync/Channel.lua` (the hold).

## Localization
No new strings (the "range" tooltip just never shows in a dungeon).

## Limits and known issues
- The opponent's fight is only seen when they are in my party or raid; a guild member in the same dungeon but in
  another group relies on the held messages alone (their turn timer plus 15 s grace).
- While a held DUEL chunk waits, the shared send queue waits too (ProfessionShare's and GuildGames' other messages);
  the client refuses them in a lockdown anyway.
- Whether the client's lockdown covers every fight in a dungeon or only boss encounters is not known yet (the
  `/ggd duel probe` of feature 140 records it).

## Changelog line
- Companion duels between guild members work inside 5-player dungeons, at any distance there.
