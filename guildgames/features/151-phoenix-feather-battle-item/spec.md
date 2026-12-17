# 151 Phoenix Feather battle item: spec

- Status: verifying
- Created: 2026-12-16
- Target version: next GuildGames minor, together with every new battle item (150-155, 160): battle item ids are wire data
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A strong revive: Phoenix Feather (Phönixfeder, 90 AzeCoin) brings a fainted companion back at 60% in a duel or outside one.

## Requirements
- R1: Catalog entry `phoenixFeather`, group `duel`, kind `battle`, `wound = "revive"`, price `90 * COIN`, name "Phoenix Feather" / "Phönixfeder", effect "Revives a fainted companion at 60% (in a duel or outside)." / deDE.
- R2: In a duel: `target = "fainted"`, the view opens the round-portrait pick of fainted team slots; `context.Revive(slot, 0.60)`. Refused without a fainted team slot (the Smelling Salts' refusal).
- R3: Outside a duel: gets a fainted companion up at 60% from Abilities > Items; refused when the companion is not fainted (the Smelling Salts' refusal).
- R4: Shows in the Abilities Items tab with its count, next to Smelling Salts.
- R5: Counts toward `Duel.ITEMS_PER_FIGHT`; leaves the inventory only when the duel applied the action.

## Non-goals
- No auto-revive when a companion faints (that would be a trinket).
- Not usable on boxed companions (the Abilities view shows party companions only).

## Design
- `Core/Minigames/Items.lua` (changed): catalog entry with the share field from 150 (`healShare = 0.60`).
- `Core/Minigames/DuelMoves.lua` (changed): `DuelMoves.PHOENIX_FEATHER_SHARE = 0.60`; `RegisterItemEffect` with `target = "fainted"` like Smelling Salts.
- `Locales/deDE.lua`, `README.md`, `CHANGELOG.md`.
- Icon: `Interface\Icons\Spell_Holy_Resurrection` (check in game)
- Data shape change: none
- Message shape change: none (new `mv` value)
- Pure logic lives in: `Items`, `DuelMoves`; WoW calls only in `Core/Game/Api.lua`.
- Steps follow the `guildgames-new-item` skill (catalog, effect, deDE, test, README/CHANGELOG, `luajit tests/run.lua`, deploy).

## Tasks
- [x] T1 (S): Share + `RegisterItemEffect` (fainted target). Verify: `test_duel.lua`: revive slot 2 at 60%, refused without a fainted slot, refused on a non-fainted slot
- [x] T2 (S): Catalog entry + deDE. Verify: catalog guard, locale test
- [x] T3 (S): Outside revive through the share field (depends on 150 T3). Verify: `test_healing_items.lua`: fainted -> 60%, wounded -> refused
- [x] T4 (S): README + CHANGELOG. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: A forged action naming a non-fainted slot (other client) -> refused by `usable`, nothing applied. Pinned by: T1
2. RF2: Feather used on the active fainted duelist (forced switch pending) -> same rules as Smelling Salts. Pinned by: T1
3. RF3: Built before 150: the share field must exist; order 150 -> 151. Pinned by: T3

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (2.4). The id travels as the `act` message's `mv`, already wire data; duels need the same addon version on both sides, so the item ships in a release and the id is never renamed or reused
- [x] Stored data: no schema change; a new id in `db.caught.items` (`Items.SanitizePersisted` already accepts every catalog id)
- [x] Trust model: n/a, items are local; the opponent's client validates the action with the same `usable` (both clients check)
- [x] Localization: name and effect as `Text["..."]` in the catalog, keys in `Locales/deDE.lua` (shop and items block)
- [x] Load order: n/a, no new file
- [x] Packaging: n/a, no new file
- [x] UI layout: the duel Items menu (`UI/DuelView.lua`) lists every owned battle item: check that up to 9 battle items fit without overlap (pure layout + overlap test); the Abilities Items tab with one more icon still fits
- [x] 3D models: n/a
- [x] Tests: `tests/test_duel.lua` (the effect, its refusals), `tests/test_items.lua` (buy, catalog guard)
- [x] Docs: README item list, CHANGELOG `## Unreleased`, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-16: one feature per item from the 11-item plan (user asked to create a feature for each); prices and effects as planned in that conversation.
- 2026-12-16: Price 90 = 2.25x Smelling Salts for 2.4x the health: a feather is a turn saved, not cheaper health.
- 2026-12-16: Depends on 150's share field; build 150 first.
- 2026-12-17: Built with 150-160 in one go (user, 2026-12-17: "implement them in one go").
- 2026-12-17: Icon `Spell_Holy_Resurrection` kept; checked in game with the batch.

## Open questions
- Icon exists in WoW Forever? (needs: game)
