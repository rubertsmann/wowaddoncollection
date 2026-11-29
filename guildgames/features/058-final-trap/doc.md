# Final Trap

Status: draft | Since version: 0.18.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A fourth Magic Trap for 9999g, owned once at most. It catches any enemy at once, world bosses too, and the enemy need not
be fighting you. It never catches an NPC of your own faction and, like every trap, does not work in dungeons or raids.
Every account can get one for free, once, with `/gg gift`.

## How to use
- UI: Shop tab (catch items) to buy it; at a target, the bag next to the rope icon opens the row with the trap; greyed out
  with the reason when it cannot act on the target.
- Commands: `/gg gift` (dev `/ggd gift`): one Final Trap, once per account.

## How it works
- Data (SavedVariables): the item count in `db.caught.items.trapFinal` (at most 1); the claimed gift in
  `db.caught.gifts = { trapFinal = true }`, validated by `Items.SanitizePersisted`. GuildGamesDB is account-wide, so the
  gift is per account.
- Messages: no change (items are local).
- Modules: `Core/Minigames/Items.lua` (entry, `TIER_RANK.worldboss`, `noFight` / `otherFaction`, `Items.TrapRefusal`,
  `Items.ClaimGift`); `Core/Minigames/AzeCaught.lua` (`TrapCatch`); `Core/Game/Api.lua` (`UnitSnapshot.faction`,
  `Api.PlayerFaction`, the hostile flag fixed in bug B006); `Core/Game/Catcher.lua` (`UseTrap`, `/gg gift`); `UI/CatchItems.lua` (`Refusal`).

## Localization
Name, effect and the gift / faction lines are `Text[...]` with German in `Locales/deDE.lua`. Factions are compared as
the client's English tokens (`UnitFactionGroup` first return).

## Limits and known issues
- `/gg gift` shows in the word list LibGuildSync prints for an unknown command.
- No NPC deny list: a faction leader of the other faction is catchable outside a raid if the client lets you target and
  attack them (hostile check). Players are never caught (not a creature GUID).
- A character with no faction yet (Neutral) counts neutral NPCs as its own faction.

## Changelog line
- New item: the Final Trap (feature 058), 9999g, one owned at most: any enemy, world bosses too, no fight needed; never your own faction. `/gg gift` gives one once per account.
