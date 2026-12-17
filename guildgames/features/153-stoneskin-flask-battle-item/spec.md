# 153 Stoneskin Flask battle item: spec

- Status: verifying
- Created: 2026-12-16
- Target version: next GuildGames minor, together with every new battle item (150-155, 160): battle item ids are wire data
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Stoneskin Flask (Steinhautphiole, 30 AzeCoin): a duel item that raises the active companion's defense by 2 stages.

## Requirements
- R1: Catalog entry `stoneskinFlask`, group `duel`, kind `battle`, price `30 * COIN`, name "Stoneskin Flask" / "Steinhautphiole", effect "Raises your companion's defense by 2 stages (duels only)." / deDE.
- R2: In a duel: `context.Boost("self", "def", 2)`.
- R3: Refused with `maxStage` (from 152) at the defense stage limit.
- R4: Outside a duel refused with `duel`; not in the Abilities Items tab.
- R5: Counts toward `Duel.ITEMS_PER_FIGHT`.

## Non-goals
- No block or shield; a stage boost only.

## Design
- `Core/Minigames/Items.lua`: catalog entry.
- `Core/Minigames/DuelMoves.lua`: `RegisterItemEffect` sharing the stage-limit check of 152 (one helper).
- `Locales/deDE.lua`, README, CHANGELOG.
- Icon: `Interface\Icons\Spell_Nature_StoneSkinTotem` (used by Toughen Hide already, so it exists; a potion icon such as `INV_Potion_67` would tell it apart: check in game)
- Data shape change: none
- Message shape change: none (new `mv` value)
- Pure logic lives in: `DuelMoves`; WoW calls only in `Core/Game/Api.lua`.
- Steps follow the `guildgames-new-item` skill (catalog, effect, deDE, test, README/CHANGELOG, `luajit tests/run.lua`, deploy).

## Tasks
- [x] T1 (S): `RegisterItemEffect` with the shared stage check. Verify: `test_duel.lua`: +2 def, refused at limit
- [x] T2 (S): Catalog entry + deDE. Verify: catalog guard, locale test
- [x] T3 (S): README + CHANGELOG. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: A negative defense stage (lowered by the opponent) -> the flask raises it by 2 from there. Pinned by: T1
2. RF2: Built before 152: the `maxStage` reason must exist; build 152 first or add it here. Pinned by: T1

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
- 2026-12-16: Same price and stages as the Rallying Horn: one pair, attack or defense.
- 2026-12-17: Built with 150-160 in one go (user, 2026-12-17).
- 2026-12-17: Icon: the potion `INV_Potion_67` (tells it apart from the Toughen Hide move icon); the default while the open question waits, checked in game.
- 2026-12-17: DEVIATION: Refusal reuses `limit` instead of `maxStage` (see 152).

## Open questions
- Icon: reuse the stoneskin totem icon or a potion icon? (needs: user)
