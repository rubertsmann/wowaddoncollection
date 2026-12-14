# 127 Auto-consume care items and energy drink: spec

- Status: verifying
- Created: 2026-12-14
- Target version: next minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Bought care items feed the party on their own: an owned item is used as soon as a need it fills drops to the critical
level, care items stack to 100, and a new Energy Drink fills energy.

## Requirements
- R1: Each tick, an active, awake companion whose hunger, thirst, affection or energy would turn critical (or empty)
  uses one owned care item (kind `care`) that fills that need, before the zone change: no streak break, no neglect
  hearts. The need goes to 100 as with a manual use.
- R2: One item per need per tick; an item that fills several needs (Feast) is used once when both are low. The first
  care item in catalog order that fills the need is used.
- R3: Nothing is used when no fitting item is owned, the companion sleeps, the need is not needed by its profile
  (undead and water) or the data is read-only.
- R4: Every care-group item (Feast, Squeaky Toy, Care Elixir, Energy Drink) stacks to 100 (was 99); saved counts up to
  100 survive the load sanitizer.
- R5: New care item **Energy Drink** (`energyDrink`, 1 AzeCoin): fills the energy of a companion (manual use too).
- R6: The player sees it: a chat line "{name} used {item}." and the care burst in the need's colour on the panel when
  it shows that companion.

## Non-goals
- No on/off option (the user asked for always-on).
- The Care Elixir (a timed booster) is not auto-used.
- No auto-buy.

## Design
- Files touched:
  - `Core/Minigames/Items.lua` (changed): `energyDrink` entry, `stack = 100` on care items, `Items.CARE_STACK`,
    `Items.AutoCare(companion, now)`, sanitizer clamp `max(stack, MAXIMUM_STACK)`.
  - `Core/Minigames/AzeCaught.lua` (changed): `live` calls `Items.AutoCare` after the decay, before `updateZones`;
    `TickResult.autoCared` = `{ companion, item }[]`.
  - `Core/Game/Catcher.lua` (changed): chat line + `AzeCaughtPanel.AutoCared`.
  - `UI/AzeCaughtPanel.lua` (changed): `Panel.AutoCared(companion, item)` burst.
  - `Locales/deDE.lua`, `tests/test_auto_care.lua` (new), `tests/test_items.lua` (price list), README, CHANGELOG.
- Data shape change: none (new item id in `db.caught.items`).
- Message shape change: none.
- Pure logic lives in: Items / AzeCaught.

## Tasks
- [x] T1 (S): catalog: Energy Drink, care stacks 100, sanitizer. Verify: test_auto_care "stack", test_items prices.
- [x] T2 (M): `Items.AutoCare` + tick hook + TickResult. Verify: test_auto_care.
- [x] T3 (S): chat line, panel burst, deDE. Verify: test_load, locale test.
- [x] T4 (S): README, CHANGELOG, doc.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: hunger and thirst both critical, one Feast owned -> one Feast used, both full. Pinned by: T2
2. RF2: companion asleep with critical hunger -> nothing used, item kept. Pinned by: T2
3. RF3: undead companion (no thirst) -> a Feast is not used for thirst. Pinned by: T2
4. RF4: Sleeping Bed worn and an Energy Drink owned -> the drink is used, the bed does not put it to sleep. Pinned by: T2
5. RF5: two active companions critical, one item -> only the first gets it, the other's streak breaks as before. Pinned by: T2

## Cross-cutting checklist (answer every line; "n/a" with a reason is fine)
- [x] Protocol: unchanged, items are local.
- [x] Stored data: no schema change; new id in items; counts up to 100 for care items.
- [x] Trust model: n/a, nothing from peers.
- [x] Localization: new texts through `Text[...]`, deDE added.
- [x] Load order: no new files.
- [x] Packaging: n/a, no new files.
- [x] UI layout: no new widgets; a burst on the existing model view and a chat line.
- [x] 3D models: n/a (existing panel model view emote only).
- [x] Tests: `tests/test_auto_care.lua` with RF1-RF5.
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-14: "lowest amount reached" = the need drops below the critical level (25 by default, per profile), checked
  before the zone change, so neither streaks nor hearts are lost (assumption, change the trigger to "empty" if wanted).
- 2026-12-14: "max 100 per item" applies to the care group (the bought food); other items keep 99.
- 2026-12-14: a sleeping companion is not auto-fed (same rule as the manual use); it is fed on waking if still low.
- 2026-12-14: Energy Drink price 1 AzeCoin like the other care items; icon `INV_Drink_04` (check in game).
- 2026-12-14: auto-use runs before the Sleeping Bed: an owned drink keeps the companion awake.

## Open questions
- Does `Interface\Icons\INV_Drink_04` exist in WoW Forever? (needs: game)
