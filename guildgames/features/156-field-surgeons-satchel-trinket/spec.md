# 156 Field Surgeons Satchel trinket: spec

- Status: verifying
- Created: 2026-12-16
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Field Surgeon's Satchel (Feldscherertasche, 700 AzeCoin): a second trinket that doubles the wound recovery of active companions (50% per hour instead of 25%).

## Requirements
- R1: Catalog entry `surgeonSatchel`, group `trinkets`, kind `trinket`, `trinket = "fastMend"`, `stack = 1`, price `700 * COIN`, name "Field Surgeon's Satchel" / "Feldscherertasche", effect "Worn: your companions' wounds heal twice as fast (50% per hour)." / deDE.
- R2: While worn (`Items.TrinketActive("fastMend")`), `Wounds.Pct` uses `Wounds.REGEN_PER_HOUR * 2` for active companions whose needs are ok; the needs rule is unchanged.
- R3: The rate changes from the moment the trinket is put on or taken off: recovery already earned is kept (settle the wounds of every active companion before the slot changes).
- R4: Wounds state text ("+{n}%/h", `Core/View/Model.lua:777`) shows the real rate.
- R5: Only one trinket is worn: the Satchel and the Sleeping Bed exclude each other (existing slot).

## Non-goals
- Boxed companions stay frozen (no recovery in the box).
- No effect on duels themselves, only on recovery between them.

## Design
- `Core/Minigames/Wounds.lua` (changed): `Wounds.RegenPerHour()` returns the rate (one place); `Pct` and the view read it.
- `Core/Minigames/Items.lua` (changed): catalog entry; `Items.Wear` settles wounds of the party before the slot changes (or a hook `AzeCaught` calls).
- `Core/View/Model.lua` (changed): state text through `Wounds.RegenPerHour()`.
- deDE, README, CHANGELOG.
- Icon: `Interface\Icons\INV_Misc_Bag_11` (check in game)
- Data shape change: none (trinket id in the existing `caught.trinket`)
- Message shape change: none
- Pure logic lives in: `Wounds`, `Items`; WoW calls only in `Core/Game/Api.lua`.
- Steps follow the `guildgames-new-item` skill (catalog, effect, deDE, test, README/CHANGELOG, `luajit tests/run.lua`, deploy).

## Tasks
- [x] T1 (S): `Wounds.RegenPerHour()` and its use in `Pct` and the view. Verify: `tests/test_wounds.lua`: 1 h with the satchel = +50, without = +25
- [x] T2 (S): Settle before the trinket slot changes. Verify: test: 1 h without, wear, 1 h with = +75 total
- [x] T3 (S): Catalog entry + deDE. Verify: catalog guard, locale test
- [x] T4 (S): README + CHANGELOG. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Wearing the satchel must not apply the double rate to the hours before it was worn (settle first). Pinned by: T2
2. RF2: A companion with a critical need recovers nothing, satchel or not. Pinned by: T1
3. RF3: Selling/losing the satchel (count 0) -> `Items.Trinket()` is nil, rate back to 25 at the next settle. Pinned by: T1

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, local
- [x] Stored data: no schema change; `caught.trinket` gets a new valid id
- [x] Trust model: n/a, items are local and nothing is sent to the guild
- [x] Localization: name and effect as `Text["..."]`, keys in `Locales/deDE.lua`; chat lines through `Text`
- [x] Load order: n/a, no new file
- [x] Packaging: n/a, no new file
- [x] UI layout: the Inventory trinket slot shows the satchel icon like the Sleeping Bed; the wound state text gets longer only by its number
- [x] 3D models: n/a
- [x] Tests: `tests/test_wounds.lua` (rate, settle on wear, needs rule), catalog guard
- [x] Docs: README item list, CHANGELOG `## Unreleased`, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-16: one feature per item from the 11-item plan (user asked to create a feature for each); prices and effects as planned in that conversation.
- 2026-12-16: Same price as the Sleeping Bed (700): the slot holds one, so the choice is the cost.
- 2026-12-17: Built with 150-160 in one go (user, 2026-12-17).
- 2026-12-17: Boxed companions: default kept (no recovery in the box; the box is unchanged).
- 2026-12-17: The settle runs for the party (`AzeCaught.Party()`) whenever the trinket slot changes, also when the Sleeping Bed is swapped: harmless (a settle only folds the recovery so far).

## Open questions
- Should the satchel also speed the innkeeper-free recovery of boxed companions? Default no (box is frozen). (needs: user)
