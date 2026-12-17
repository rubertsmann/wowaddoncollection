# 158 Campfire Kit rest item: spec

- Status: verifying
- Created: 2026-12-16
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Campfire Kit (Lagerfeuer-Set, 100 AzeCoin): a new item kind `rest` that gives the party the innkeeper's rest anywhere: wounds healed, fainted companions up, all needs full.

## Requirements
- R1: Catalog entry `campfireKit`, group `care`, new kind `rest`, price `100 * COIN`, name "Campfire Kit" / "Lagerfeuer-Set", effect "Rests your party anywhere like at an inn: heals, revives and fills all needs." / deDE.
- R2: `Items.EFFECTS.rest` calls `Innkeeper.RestParty(AzeCaught.Party())` (the same rule as the innkeeper, one helper) and succeeds only when it rested at least one companion.
- R3: Refused with `nothingToRest` when every party companion is at full health with all needs full; refused with `busy` during a duel, a training or a dungeon boss fight.
- R4: Used from the Shop/Inventory Use button; the chat line names the companions rested and a care burst plays on the pet view.
- R5: The item is removed only on success.

## Non-goals
- Not the innkeeper dialog or its portrait parade.
- No effect on boxed companions (the innkeeper rule is party only).

## Design
- `Core/Minigames/Items.lua` (changed): `EFFECTS.rest`, refusal texts; catalog entry.
- `Core/Minigames/Innkeeper.lua` (read only): `RestParty` is reused as is.
- `UI/ShopView.lua` (changed if needed): Use button for kind `rest`.
- `tests/test_items.lua` (changed): guard kind list.
- deDE, README, CHANGELOG.
- Icon: `Interface\Icons\Spell_Fire_Fire` or a campfire icon (needs a check in game)
- Data shape change: none
- Message shape change: none
- Pure logic lives in: `Items`, `Innkeeper`; WoW calls only in `Core/Game/Api.lua`.
- Steps follow the `guildgames-new-item` skill (catalog, effect, deDE, test, README/CHANGELOG, `luajit tests/run.lua`, deploy).

## Tasks
- [x] T1 (M): `EFFECTS.rest` + refusals + guard kind. Verify: `tests/test_items.lua`: wounded party healed, fainted up, needs 100, refused when all full, refused busy
- [x] T2 (S): Shop/Inventory Use for kind `rest`; chat line + burst. Verify: test_load Shop part; in game
- [x] T3 (S): Catalog entry + deDE. Verify: catalog guard, locale test
- [x] T4 (S): README + CHANGELOG. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Party all full -> refused and the kit is kept (not wasted). Pinned by: T1
2. RF2: Used during a duel -> refused `busy`; the duel's wound shares are not changed mid-fight. Pinned by: T1
3. RF3: Kit and the innkeeper must give the same result (one helper; a test compares both). Pinned by: T1

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged
- [x] Stored data: no schema change; a new kind needs `Items.SanitizePersisted` to accept it (catalog based)
- [x] Trust model: n/a, items are local and nothing is sent to the guild
- [x] Localization: name and effect as `Text["..."]`, keys in `Locales/deDE.lua`; chat lines through `Text`
- [x] Load order: n/a, no new file
- [x] Packaging: n/a, no new file
- [x] UI layout: Shop row and Inventory Use button like other care items; no new frame
- [x] 3D models: n/a
- [x] Tests: `tests/test_items.lua` (effect, refusals, same as innkeeper), guard kind list
- [x] Docs: README item list, CHANGELOG `## Unreleased`, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-16: one feature per item from the 11-item plan (user asked to create a feature for each); prices and effects as planned in that conversation.
- 2026-12-16: New kind, not `care`: care items act on one companion and are auto-used; a 100-coin kit must never be auto-used.
- 2026-12-17: Built with 150-160 in one go (user, 2026-12-17).
- 2026-12-17: Auto care never uses it (default; kind `rest`, never `care`).
- 2026-12-17: "Rested" means: no wound, nobody asleep or starving, every need at `AzeCaught.FULL_LEVEL` (95) or more (`Innkeeper.NeedsRest`): needs always drift below 100, so 100 would never refuse.
- 2026-12-17: DEVIATION: R3: the refusal reason is `rested` (not `nothingToRest`). R4: no care burst on the pet view (no helper for one exists); chat line, status line and the innkeeper sound instead.

## Open questions
- Should auto care ever use it? Default never. (needs: user)
