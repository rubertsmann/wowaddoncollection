# Companion duels: battle items

Status: done | Since version: 1.5.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Two shop items for companion duels, in the new Shop group "Duel items". **Healing Draught** (20 AzeCoin) heals the
active companion by 35% of its health. **Smelling Salts** (40 AzeCoin) bring a fainted companion of the team back
with 25%; it waits on the bench until it is switched in. Each use is the turn; at most 3 item uses per side and fight.

## How to use
- In a duel, on my turn: the bag button opens the owned battle items as icons with a count badge (tooltip: name,
  effect, count, why it is greyed). Healing Draught acts at once. Smelling Salts open the team as round 3D portraits;
  only a fainted one can be chosen (Back returns to the items).
- Greyed bag: none owned ("No battle items") or the fight's 3 are used ("No battle items left this fight.").
- The Inventory shows them without a Use button (a hint says to use them in a duel).
- Dev: `/ggd caught setup items` (3 of every item), `/ggd duel bot`.

## How it works
- Data (SavedVariables): the existing `db.caught.items` (id -> count); new ids `healingDraught`, `smellingSalts`.
- Messages: no change. 091's `act` already carries `a = "item"`, `mv` = the item id, `sl` = the target slot.
- Engine: `Duel.Refusal`/`Duel.Apply` (from 090) check the per-fight count (`Duel.ITEMS_PER_FIGHT`, in the checksum)
  and the item's `usable`; both clients check, so a peer's 4th use ends the duel as desync.
- Modules: `Core/Minigames/Items.lua` (catalog, `EFFECTS.battle` refuses outside a duel),
  `Core/Minigames/DuelMoves.lua` (`RegisterItemEffect`: name, effect and icon from the catalog; `target = "fainted"`;
  the two effects), `UI/DuelView.lua` (Items menu, target pick; the item leaves the inventory only when the session
  took the action), `Core/View/DuelModel.lua` (refusal texts; the item icon, heal bubbles and revive ring plans).
- Adding a battle item: `guildgames-new-item` skill, section 3.

## Localization
Names, effect lines, refusal texts and the Shop hint are `Text[...]` keys with deDE entries (Heiltrank, Riechsalz).
Only the item id goes on the wire.

## Limits and known issues
- The inventory is self-reported (trust model): the opponent checks only the per-fight count, not ownership.
- In the dev "both" mode both sides use my own inventory.
- A duel that ends (desync, leave) after the `act` went out keeps the item used.
- The bot never uses items.

## Verification
See [verify.md](verify.md): offline 478 passed, 0 failed; in game confirmed by the QA run (2026-12-10).
