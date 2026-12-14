# Auto-consume care items and energy drink

Status: verifying | Since version: next | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Bought care items look after the party on their own. When hunger, thirst, affection or energy of an active, awake
companion is about to turn critical, an owned Feast, Squeaky Toy or Energy Drink that fills that need is used on it,
before the zone change: the streaks stay and no heart is lost to neglect. Care items stack to 100. The new Energy Drink
(1 AzeCoin) fills energy.

## How to use
- Buy care items in the Shop (Care group). Nothing else: they are used when needed. A chat line "{name} used {item}."
  and the care burst on the panel show each use. Manual Use still works.

## How it works
- Data: no shape change; `db.caught.items.energyDrink` is a new id. Care-group items have `stack = Items.CARE_STACK` (100);
  the load sanitizer keeps counts up to an item's own stack.
- Messages: no change (items are local).
- Modules: `Items.AutoCare(companion, now)` (Core/Minigames/Items.lua) runs from `live` in AzeCaught.Tick after the decay
  and before the zones update; it uses `Items.Use` (journal `item.use` + `care.auto`). `TickResult.autoCared` feeds
  `Catcher.OnTick` (chat) and `AzeCaughtPanel.AutoCared` (burst).
- Order: first care item in catalog order that fills the need (Feast, Squeaky Toy, Energy Drink). One Feast fills
  hunger and thirst together. Runs before the Sleeping Bed: an owned drink keeps the companion awake.

## Localization
New texts "Energy Drink", "Fills the energy of your companion.", "{name} used {item}." (deDE added).

## Limits and known issues
- A sleeping companion is not fed (same as manual use); it is fed on the first tick after waking if still low.
- With several companions low and one item left, the first in the active list gets it.
- The Care Elixir (timed booster) is not used on its own.
