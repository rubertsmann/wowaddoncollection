# NPC duel icon at the nameplate

Status: verifying | Since version: 1.6.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
NPC companion duels start the same way as duels with guild members: target an NPC you cannot attack and the
crossed-swords icon appears right of its nameplate (or right of the target frame when nameplates are off). The duel
button on dialog windows (gossip, quest, vendor, trainer) is gone.

## How to use
- Target a friendly NPC within about 28 yards, click the icon. Tooltip: its team, your record, the reward.
- Greyed icon with a badge: too far away, combat, no companion, a duel or game running, no creatures for a team.
- No icon: attackable mobs (or when the client does not say), dead NPCs, inside instances, while a duel is open.
- Turn it off: Options > AddOns > GuildGames AZEcaught > Companion duels > "NPC duel icon: on/off", or
  `/gg caught duelicon on|off` (no word toggles). The player duel icon is not affected.

## How it works
- Rule: `NpcDuels.CanChallenge(facts)` (pure, `Core/Minigames/NpcDuels.lua`).
- Client reads: `Api.TargetNpcFacts(meInCombat)` (npc id, attackable, dead, combat, range; range only out of
  combat) and `Api.NpcInfo(unit)` (was `DialogNpc`; read once per targeted NPC).
- UI: `UI/DuelInvite.lua` holds the one button; an NPC target takes the NPC path (facts, tooltip, click from
  `UI/NpcDuelButton.lua`), anything else the player path.
- "Met" counts once per targeting in range (targeting another unit or nothing, then the NPC again, counts again).
- Data: `db.ui.duels.npcIcon` (account-wide, absent = on). No messages.

## Limits and known issues
- No duels against attackable mobs or instance bosses (by decision).
- The range check uses `CheckInteractDistance` (~28 yd) and is not read in combat (grey "combat" then).

## Localization
New lines "NPC duel icon: on/off" and the option tooltip in deDE; the range sentence is reused.
