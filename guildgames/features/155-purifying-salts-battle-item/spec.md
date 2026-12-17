# 155 Purifying Salts battle item: spec

- Status: verifying
- Created: 2026-12-16
- Target version: next GuildGames minor, together with every new battle item (150-155, 160): battle item ids are wire data
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Purifying Salts (Reinigungssalz, 25 AzeCoin): a duel item that removes the cleansable statuses (`DuelMoves.CLEANSED`) from the active companion.

## Requirements
- R1: Catalog entry `purifyingSalts`, group `duel`, kind `battle`, price `25 * COIN`, name "Purifying Salts" / "Reinigungssalz", effect "Removes burn, poison, bleed, decay, stun, sleep, silence and taunt from your companion (duels only)." / deDE.
- R2: In a duel: removes every status in `DuelMoves.CLEANSED` from the user through a `context.Cleanse()` helper and emits a `cleanse` event (the existing one, if abilities already cleanse; else a new event kind with a `PLANS` entry).
- R3: Refused with a new reason `nothingToCleanse` when the active companion has none of them (text in `Model.DuelRefusalText` + deDE).
- R4: Usable while the companion is stunned or asleep: an item is the side's action, not the companion's move (check how the engine skips a stunned duelist's turn; decide and record).
- R5: Outside a duel refused with `duel`.

## Non-goals
- No removal of the opponent's buffs.
- No immunity after the cleanse.

## Design
- `Core/Minigames/DuelMoves.lua`: `context.Cleanse()` (skill `guildgames-new-move`, if abilities already cleanse reuse that code), `RegisterItemEffect`.
- `Core/Minigames/Duel.lua`: only if a stunned/asleep side cannot pick an item today (T1 finds out).
- `Core/View/DuelModel.lua`: refusal text; `PLANS.cleanse` if new.
- Items catalog, deDE, README, CHANGELOG.
- Icon: `Interface\Icons\Spell_Holy_DispelMagic` (check in game)
- Data shape change: none
- Message shape change: none (new `mv` value)
- Pure logic lives in: `DuelMoves`, `Duel`; WoW calls only in `Core/Game/Api.lua`.
- Steps follow the `guildgames-new-item` skill (catalog, effect, deDE, test, README/CHANGELOG, `luajit tests/run.lua`, deploy).

## Tasks
- [x] T1 (S): Read how stun/sleep skip a turn and whether an item can be picked then; record the decision. Verify: log entry
- [x] T2 (M): `context.Cleanse()` + `RegisterItemEffect` + `nothingToCleanse`. Verify: `test_duel.lua`: poison+stun removed, guard kept, refused without statuses
- [x] T3 (S): Catalog entry + deDE + refusal text (+ `PLANS.cleanse` if new). Verify: catalog guard, locale test, `test_duel_view_model.lua`
- [x] T4 (S): README + CHANGELOG. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Guard, counter, shield (good statuses) stay; only `CLEANSED` kinds go. Pinned by: T2
2. RF2: Asleep companion: if items are blocked while asleep the salts are useless against sleep; the decision in T1 must keep the effect line true. Pinned by: T1
3. RF3: Two clients resolve the same cleanse (deterministic order of the status list). Pinned by: T2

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
- 2026-12-17: Built with 150-160 in one go (user, 2026-12-17).
- 2026-12-17: T1: stun and sleep skip the side's turn in `beginTurn` before the player can act, so the salts can never meet them. Chosen: leave stun and sleep out of the effect line (no engine change). The open question is answered by the default; the user can still ask for items while stunned.
- 2026-12-17: The salts also undo lowered stages: they reuse the cleanse effect of the abilities (one helper per job).
- 2026-12-17: DEVIATION: R2/R4: the effect text lists burn, poison, bleed, decay, silence and taunt plus lowered stats (the existing cleanse also resets negative stages); stun and sleep are not named.

## Open questions
- If stunned/asleep sides cannot use items today: allow the salts (only them) then, or drop stun/sleep from the effect? (needs: user, after T1)
