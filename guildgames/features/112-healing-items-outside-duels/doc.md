# Healing items outside duels

Status: done | Since version: 1.6.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Healing Draught and Smelling Salts, the two companion duel items, also work outside a duel. A draught heals a wounded
companion by 35% of its health (up to full); salts get a fainted companion up with 25%. Prices and shop group are
unchanged.

## How to use
- UI: AZEcaught panel, Abilities tab. Two tabs over the bottom list: "Books" (the spellbooks, as before) and
  "Healing". The Healing tab lists both items with count and short effect; a click uses one on the companion shown
  (arrows switch companions). A greyed row says why in its tooltip: none owned, full health, fainted (needs salts),
  not fainted (salts), or a duel runs. The chosen tab is kept for the session.
- Dev: `/ggd caught setup items` gives 3 of each item; `/ggd wounds random` or `/ggd wounds set <n> <pct>` wounds.

## How it works
- Data (SavedVariables): no change; the inventory count (`db.caught.items`) and the companion's `hpPct`/`hpAt` (108).
- Messages: no change.
- Modules: `Core/Minigames/Items.lua` (`wound` field, `WoundRefusal`, `WoundItems`, `UseOnCompanion`, the battle
  effect outside a duel, journal `wounds.item`); `UI/AbilitiesView.lua` (tabs, Healing rows, `UseHealing`: sound,
  sparks, result line, `ITEMS_CHANGED` and `CAUGHT_CHANGED` so the other views redraw).

## Localization
Tab names, short effects, refusal texts, the hint and the result lines are translated (deDE). Nothing is sent.

## Limits and known issues
- Only from the Abilities view; the inventory and other views do not use them.
- Inside a duel the Items menu of the duel is the only way, as before.
