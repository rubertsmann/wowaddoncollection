# 154 Throwing Caltrops battle item: spec

- Status: verifying
- Created: 2026-12-16
- Target version: next GuildGames minor, together with every new battle item (150-155, 160): battle item ids are wire data
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Throwing Caltrops (Wurfkrähenfüße, 25 AzeCoin): a duel item that hits the opponent's active duelist with a physical power-40 attack.

## Requirements
- R1: Catalog entry `caltrops`, group `duel`, kind `battle`, price `25 * COIN`, name "Throwing Caltrops" / "Wurfkrähenfüße", effect "Hits the opponent for physical damage (power 40, duels only)." / deDE.
- R2: In a duel: `context.Damage(40, { element = "physical" })` with the user's attack against the target's defense, the normal damage roll, block and shield rules; it never misses (accuracy 100).
- R3: Usable whenever the duel lets the side act (no extra refusal beyond the shared ones).
- R4: Outside a duel refused with `duel`.
- R5: Counts toward `Duel.ITEMS_PER_FIGHT`.

## Non-goals
- No status effect (bleed) on the hit.
- No type strengths or weaknesses beyond what `physical` already has.

## Design
- `Core/Minigames/Items.lua`: catalog entry.
- `Core/Minigames/DuelMoves.lua`: `RegisterItemEffect` calling `Damage` (check what options `Damage` takes for element and accuracy).
- `Core/View/DuelModel.lua`: the hit uses the existing `hit` plan.
- deDE, README, CHANGELOG.
- Icon: `Interface\Icons\Ability_Hunter_..` (no fitting icon known: needs a check in game; fallback `INV_Misc_Ammo_Bullet_01`)
- Data shape change: none
- Message shape change: none (new `mv` value)
- Pure logic lives in: `DuelMoves`; WoW calls only in `Core/Game/Api.lua`.
- Steps follow the `guildgames-new-item` skill (catalog, effect, deDE, test, README/CHANGELOG, `luajit tests/run.lua`, deploy).

## Tasks
- [x] T1 (S): `RegisterItemEffect` with `Damage(40)`. Verify: `test_duel.lua`: damage within the roll range, halved by a block, absorbed by a shield
- [x] T2 (S): Catalog entry + deDE. Verify: catalog guard, locale test
- [x] T3 (S): README + CHANGELOG. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: The hit faints the opponent's last duelist -> the duel ends as with a move (win path, rewards). Pinned by: T1
2. RF2: Counter status on the target -> answered like any physical hit. Pinned by: T1
3. RF3: Balance: power 40 > base Attack 28 but costs an item slot; 3 caltrops = 75 AzeCoin. Pinned by: decision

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
- 2026-12-16: Power 40 fixed, not scaled by item: it uses the companion's attack, so a strong companion throws harder.
- 2026-12-17: Built with 150-160 in one go (user, 2026-12-17).
- 2026-12-17: Icon: the spec fallback `INV_Misc_Ammo_Bullet_01`, checked in game.

## Open questions
- Icon (needs: game).
