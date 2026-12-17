# 150 Greater Healing Draught battle item: spec

- Status: verifying
- Created: 2026-12-16
- Target version: next GuildGames minor, together with every new battle item (150-155, 160): battle item ids are wire data
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A stronger, pricier healing item for long dungeon boss duels: Greater Healing Draught (Großer Heiltrank, 50 AzeCoin) heals 65% in a duel and a wounded companion by 65% outside one.

## Requirements
- R1: Catalog entry `greaterDraught`, group `duel`, kind `battle`, `wound = "heal"`, price `50 * COIN`, name "Greater Healing Draught" / "Großer Heiltrank", effect "Heals 65% (in a duel or a wounded companion)." / deDE.
- R2: In a duel it heals the active companion by `DuelMoves.GREATER_DRAUGHT_SHARE` (0.65) of its maximum, through `context.Heal`; refused like the Healing Draught (full health: the existing refusal).
- R3: Outside a duel it heals a wounded companion by 65% from Abilities > Items; refusals as `Items.WoundRefusal` gives for the Healing Draught (full, fainted, busy).
- R4: It shows as an icon with its count in the Abilities view's Items tab, next to the Healing Draught.
- R5: It counts toward `Duel.ITEMS_PER_FIGHT` and leaves the inventory only when the duel applied the action.

## Non-goals
- No change to the Healing Draught's share or price.
- No auto-use (auto care covers needs, not wounds).

## Design
- `Core/Minigames/Items.lua` (changed): catalog entry; `Items.EFFECTS.battle` reads the share of the item's duel effect (`DuelMoves.ITEMS[id].share`), so the duel and the outside use share one number.
- `Core/Minigames/DuelMoves.lua` (changed): `DuelMoves.GREATER_DRAUGHT_SHARE = 0.65`; one `RegisterItemEffect` at the end.
- `UI/AbilitiesView.lua`: unchanged, the Items tab is built from the catalog (`Items.CompanionItems`); tiles wrap to more rows.
- `Locales/deDE.lua`, `README.md`, `CHANGELOG.md` (changed).
- Icon: `Interface\Icons\INV_Potion_53` (major healing potion look; check in game)
- Data shape change: none (new item id in `db.caught.items`)
- Message shape change: none (new `mv` value of the existing `act` message)
- Pure logic lives in: `Items` and `DuelMoves`; WoW calls only in `Core/Game/Api.lua`.
- Steps follow the `guildgames-new-item` skill (catalog, effect, deDE, test, README/CHANGELOG, `luajit tests/run.lua`, deploy).

## Tasks
- [x] T1 (S): Share constant and `RegisterItemEffect` for `greaterDraught`. Verify: `test_duel.lua` heals 65% of max, refused at full health
- [x] T2 (S): Catalog entry + deDE keys. Verify: catalog guard and locale test in `luajit tests/run.lua`
- [x] T3 (S): `Items.EFFECTS.battle` outside branch uses the item's share. Verify: `test_healing_items.lua` 40% -> 100% capped, 10% -> 75%
- [x] T4 (S): Abilities Items tab shows it. Verify: test_load Items tab part; in game: icon with count
- [x] T5 (S): README + CHANGELOG lines. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Outside heal on a fainted companion -> refused (a heal is not a revive), item kept. Pinned by: T3
2. RF2: Healing Draught still heals 35% after the share refactor. Pinned by: T3
3. RF3: Duel at the 3-item limit -> refused by both clients, item kept. Pinned by: T1

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (2.4). The id travels as the `act` message's `mv`, already wire data; duels need the same addon version on both sides, so the item ships in a release and the id is never renamed or reused
- [x] Stored data: no schema change; a new id in `db.caught.items` (`Items.SanitizePersisted` already accepts every catalog id)
- [x] Trust model: n/a, items are local; the opponent's client validates the action with the same `usable` (both clients check)
- [x] Localization: name and effect as `Text["..."]` in the catalog, keys in `Locales/deDE.lua` (shop and items block)
- [x] Load order: n/a, no new file
- [x] Packaging: n/a, no new file
- [x] UI layout: the duel Items menu (`UI/DuelView.lua`) lists every owned battle item: check that up to 9 battle items fit without overlap (pure layout + overlap test); the Abilities Items tab row with one more icon (Greater Draught) still fits
- [x] 3D models: n/a
- [x] Tests: `tests/test_duel.lua` (the effect, its refusals), `tests/test_items.lua` (buy, catalog guard)
- [x] Docs: README item list, CHANGELOG `## Unreleased`, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-16: one feature per item from the 11-item plan (user asked to create a feature for each); prices and effects as planned in that conversation.
- 2026-12-16: Price 50 = 2.5x the Healing Draught for 1.9x the heal: the value is fewer item turns (3 per fight), not cheaper healing.

## Decisions (build)
- 2026-12-17: the share lives on the `RegisterItemEffect` entry (`share`), not a catalog field `healShare`: one number per item, in DuelMoves next to its constant. Menu order: draught 1, greater 2, salts 3.

## Open questions
- Icon exists in WoW Forever? (needs: game)
