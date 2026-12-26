# Duels with other guilds

Status: built, in-game checks open | Since version: next minor | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Players who say yes can start a companion duel at the nameplate of a nearby player from another guild, or without a
guild. Boards, dailies, weeklies and records stay in the guild. The first win of the day pays 20 AzeCoin.

## How to use
- One question after the first login ("no" when closed). Later: Options > AddOns > GuildGames AZEcaught > Companion duels.
- Target a player of another guild who also said yes: the crossed swords appear at their name.
- The invite shows their guild and has Accept, Decline and Block. Unblock in the options.
- Arena view, Duels: the opponents from other guilds with won, lost and both last teams.
- Dev build: `/ggd duel outside` (state) and `/ggd duel outside send` (one test message per way).

## How it works
- Messages: [protocol](../../docs/protocol.md), "Duels with other guilds". Prefix `GGDuel`, protocol 1.0, LibGuildSync MINOR 13.
- Data: `ui.duels.outside` (nil = not asked), `ui.duels.nicknames`, `duelBlocks`, `caught.outsideDuels`, `caught.outsidePaid`.
- Modules: `Core/Minigames/OutsideDuels.lua` (rules, pure), `Core/Net/OutsideChannel.lua` (transport),
  `Core/Game/Duels.lua` (second endpoint), `UI/OutsideDuelsPrompt.lua`, `UI/DuelInvite.lua`, `UI/DuelPrompt.lua`.

## Localization
All texts English and German. Creature names come from the receiver's own library; only a nickname is sent as text.

## Limits and known issues
- Whether this client passes addon messages on a chat channel is unknown until T1. Without it, asking goes by whisper.
- The channel takes one of the ten chat channel slots. Its name is in the files: treat it as public.
- Both players need the same addon version. A modified client can cheat; the reward is kept small.

## Changelog line
- Companion duels with players of other guilds (optional, asked once).
