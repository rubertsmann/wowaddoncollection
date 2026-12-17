# 152 Rallying Horn battle item: spec

- Status: verifying
- Created: 2026-12-16
- Target version: next GuildGames minor, together with every new battle item (150-155, 160): battle item ids are wire data
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Rallying Horn (Sammelhorn, 30 AzeCoin): a duel item that raises the active companion's attack by 2 stages, so the weaker base moves can still finish a boss.

## Requirements
- R1: Catalog entry `rallyingHorn`, group `duel`, kind `battle` (no `wound`), price `30 * COIN`, name "Rallying Horn" / "Sammelhorn", effect "Raises your companion's attack by 2 stages (duels only)." / deDE.
- R2: In a duel: `context.Boost("self", "atk", 2)` with the `boost` event (existing animation plan).
- R3: Refused with a new reason `maxStage` when the active companion's attack is already at `DuelMoves.STAGE_LIMIT` (a line in `Model.DuelRefusalText` + deDE).
- R4: Outside a duel: refused with `duel` (it is not a heal/revive item), and it is not in the Abilities Items tab.
- R5: Counts toward `Duel.ITEMS_PER_FIGHT`.

## Non-goals
- No boost on the opponent (no debuff item).
- Stages end as stages end today (switch out).

## Design
- `Core/Minigames/Items.lua`: catalog entry.
- `Core/Minigames/DuelMoves.lua`: `RegisterItemEffect` with `usable` checking the stage limit.
- `Core/View/DuelModel.lua`: `Model.DuelRefusalText.maxStage` (shared with 153).
- `Locales/deDE.lua`, README, CHANGELOG.
- Icon: `Interface\Icons\INV_Misc_Horn_01` (check in game)
- Data shape change: none
- Message shape change: none (new `mv` value)
- Pure logic lives in: `DuelMoves`; WoW calls only in `Core/Game/Api.lua`.
- Steps follow the `guildgames-new-item` skill (catalog, effect, deDE, test, README/CHANGELOG, `luajit tests/run.lua`, deploy).

## Tasks
- [x] T1 (S): `RegisterItemEffect` + `maxStage` refusal. Verify: `test_duel.lua`: +2 from 0, +1 from limit-1 (clamped), refused at the limit
- [x] T2 (S): Catalog entry + deDE + refusal text. Verify: catalog guard, locale test, `test_duel_view_model.lua` refusal text
- [x] T3 (S): Outside use refused with `duel`; not in the Items tab. Verify: `test_items.lua`
- [x] T4 (S): README + CHANGELOG. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: At limit-1 the horn gives +1 and is still used (not refused); the event says st = 1. Pinned by: T1
2. RF2: Inventory Use button for a non-wound battle item -> `duel` refusal, item kept. Pinned by: T3
3. RF3: Three horns in one fight then a fourth -> `items` refusal on both clients. Pinned by: T1

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (2.4). The id travels as the `act` message's `mv`, already wire data; duels need the same addon version on both sides, so the item ships in a release and the id is never renamed or reused
- [x] Stored data: no schema change; a new id in `db.caught.items` (`Items.SanitizePersisted` already accepts every catalog id)
- [x] Trust model: n/a, items are local; the opponent's client validates the action with the same `usable` (both clients check)
- [x] Localization: name and effect as `Text["..."]` in the catalog, keys in `Locales/deDE.lua` (shop and items block)
- [x] Load order: n/a, no new file
- [x] Packaging: n/a, no new file
- [x] UI layout: the duel Items menu (`UI/DuelView.lua`) lists every owned battle item: check that up to 9 battle items fit without overlap (pure layout + overlap test)
- [x] 3D models: n/a
- [x] Tests: `tests/test_duel.lua` (the effect, its refusals), `tests/test_items.lua` (buy, catalog guard)
- [x] Docs: README item list, CHANGELOG `## Unreleased`, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-16: one feature per item from the 11-item plan (user asked to create a feature for each); prices and effects as planned in that conversation.
- 2026-12-16: 2 stages, not 1: an item turn must be worth more than the Empower base move (+1).
- 2026-12-17: Built with 150-160 in one go (user, 2026-12-17).
- 2026-12-17: DEVIATION: The refusal at the stage limit reuses the existing reason `limit` ("Already at +3.", the Attack Up / Defense Up text) instead of a new `maxStage`: same meaning, one text.

## Open questions
- Icon exists? (needs: game)
