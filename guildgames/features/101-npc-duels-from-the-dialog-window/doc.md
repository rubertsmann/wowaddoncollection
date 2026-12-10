# NPC duels from the dialog window

Status: done | Since version: 1.5.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every friendly NPC you can talk to (gossip, quest, vendor, trainer) can be challenged to a companion duel. Its team
comes from a seed of the NPC (npc id, map, level) over the shipped creature library: the same team every time and for
everyone on one addon version. The first win against an NPC pays your team XP and AzeCoin once; every result is
counted (found, lost, won).

## How to use
- Talk to an NPC: the crossed-swords icon hangs right outside the dialog window. Hover: the NPC's team, your record,
  the reward. Click: pick your team as in a guild duel and fight the NPC's bot.
- AZEcaught > Collection > Duels: every NPC you fought, won : lost, newest first; hover for its look, record and
  where it was found; select one and click "Show on map": the world map opens there with the game's map pin, or
  "Duel teams": both teams of your last duel against it (abilities, who was knocked out).
- Dev build: `/ggd npcduel` (the dialog NPC or the target; or `<npc id> <level> [map]`) prints the team and starts.

## How it works
- `Core/Minigames/NpcDuels.lua` (pure): `SeedText`, `TeamSize` (1 + level / 12, at most 6), `Team` (library creatures
  near the NPC's level, each at level -2..+1, arena level 1 + level / 10, 4 abilities from the seed), `Refusal`,
  `NoteFound`, `Finish` (records; first win: XP_ENTER + XP_KNOCKOUT per companion, 5 + level / 4 AzeCoin, wallet kind
  `npcduel`), `Rewarded`, `SanitizePersisted`.
- `Core/Game/Duels.lua` `StartNpc`: my local seat against `DuelBot.Controller{ordered, name}`; `Api.DialogNpc` reads
  unit "npc"; `UI/NpcDuelButton.lua` places the button (`Layout`), the tooltip and the end-of-duel line.
- Data: `db.creatures.learned[npc].duel = { f, l, w }` (account-wide, in the creature library), `caught.npcDuels[npc]
  = true` (reward paid, per character). No messages.

## Localization
Tooltip, refusals and chat lines in deDE; NPC and creature names are client text.

## Limits and known issues
- NPC team strength against trained companions is a first guess.
- The library is thin below level 30: low NPCs field higher creatures scaled down to their level.

## Changelog line
- NPC duels: challenge any NPC you can talk to; same team for everyone; XP and coins for the first win.
