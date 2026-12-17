# Greater Healing Draught battle item

Status: built, verifying in game | Since version: next GuildGames minor (with 151-155, 160) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A stronger healing item for long boss duels: 50 AzeCoin, heals the active companion by 65% of its maximum health in a
companion duel (uses the turn, counts toward the 3 items per fight). Outside a duel it heals a wounded companion by 65%.

## How to use
- Shop > Duel items: buy it.
- In a companion duel: Items > Greater Healing Draught (between the Healing Draught and the Smelling Salts).
- Outside a duel: AZEcaught > Abilities > Items tab, click its icon on the companion shown.

## How it works
- Data (SavedVariables): a new id `greaterDraught` in `db.caught.items`; no schema change.
- Messages: no new type; the id travels as `mv` of the duel `act` message, so both duelists need this version.
- Modules: `Core/Minigames/Items.lua` (catalog entry; `Items.EFFECTS.battle` reads `DuelMoves.ITEMS[id].share` for
  the outside heal), `Core/Minigames/DuelMoves.lua` (`GREATER_DRAUGHT_SHARE = 0.65`, its `RegisterItemEffect`).

## Localization
Name and effect line are `Text[...]` keys with deDE ("Großer Heiltrank"). Nothing display-side is sent.

## Limits and known issues
- Refused at full health (duel and outside) and on a fainted companion outside a duel (a heal is not a revive).
- Icon `Interface\Icons\INV_Potion_53` is not yet checked in WoW Forever.

## Changelog line
- New duel item: Greater Healing Draught (50 AzeCoin) heals 65% in a duel or a wounded companion from the Items tab.
