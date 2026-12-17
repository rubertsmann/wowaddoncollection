# 160 Mirror Shard battle item: spec

- Status: verifying
- Created: 2026-12-16
- Target version: next GuildGames minor, together with every new battle item (150-155, 160): battle item ids are wire data
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Mirror Shard (Spiegelscherbe, 80 AzeCoin): a duel item that uses the opponent's last move against it, so a dungeon boss's own move can be turned on the boss.

## Requirements
- R1: Catalog entry `mirrorShard`, group `duel`, kind `battle`, price `80 * COIN`, name "Mirror Shard" / "Spiegelscherbe", effect "Uses the move the opponent used last, with your companion's strength (duels only)." / deDE.
- R2: In a duel: the user resolves the move in the opponent active duelist's `lastMove` (`Core/Minigames/Duel.lua:260`) with its own context (attack, level, self effects act on the user) through a new helper `context.UseMove(moveID)`; accuracy applies (a miss uses the shard).
- R3: Refused with `nothingToMirror` when the opponent's active duelist has no `lastMove` (not acted yet, last action was an item or switch, turn skipped). Base moves (Attack, Block, ...) can be mirrored.
- R4: Refused with `mirrorOnce` when the side used a Mirror Shard last turn (no ping-pong of one boss move).
- R5: The copied move does not go on the user's cooldown and does not set the user's `lastMove` to it (a mirror of a mirror is the original move only if the opponent used it).
- R6: A `mirror` event (new kind, `PLANS.mirror`: silver flash from the opponent to the user) plays before the copied move's own events.
- R7: Counts toward `Duel.ITEMS_PER_FIGHT`.

## Non-goals
- No copy of items or switches.
- No permanent learning of the copied move.

## Design
- `Core/Minigames/DuelMoves.lua` (changed): `context.UseMove(moveID)` (skill `guildgames-new-move`), `RegisterItemEffect` with `usable` for both refusals.
- `Core/Minigames/Duel.lua` (changed): keep `lastMove` of the opponent until it acts again (check where it is cleared, line 428), and a per-side `mirroredTurn` for `mirrorOnce`.
- `Core/View/DuelModel.lua` (changed): `PLANS.mirror`, two refusal texts.
- Items catalog, deDE, README, CHANGELOG.
- Icon: `Interface\Icons\INV_Misc_Gem_Crystal_01` or `Spell_Shadow_DetectInvisibility` (check in game)
- Data shape change: none in SavedVariables; duel state gains `mirroredTurn` per side (in memory, both clients derive it from the same actions)
- Message shape change: none (new `mv` value); the state is recomputed on both clients, so both must run the same version (release batch)
- Pure logic lives in: `DuelMoves`, `Duel`; WoW calls only in `Core/Game/Api.lua`.
- Steps follow the `guildgames-new-item` skill (catalog, effect, deDE, test, README/CHANGELOG, `luajit tests/run.lua`, deploy).

## Tasks
- [x] T1 (S): Read how `lastMove` is set and cleared (Duel.lua:260, :428); record when a skipped turn clears it. Verify: log entry
- [x] T2 (M): `context.UseMove(moveID)`: resolve another move with the user's context, no cooldown, no lastMove change. Verify: `test_duel.lua`: copies a damage move (damage from the user's attack), a self-heal heals the user, a boss move works
- [x] T3 (M): `RegisterItemEffect` + `nothingToMirror` + `mirrorOnce` + `mirroredTurn`. Verify: `test_duel.lua`: refused before the opponent acted, after a switch, twice in a row; allowed again a turn later
- [x] T4 (S): `PLANS.mirror` + refusal texts + deDE. Verify: `test_duel_view_model.lua`, locale test
- [x] T5 (S): Catalog entry. Verify: catalog guard
- [x] T6 (S): README + CHANGELOG. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Both clients resolve the mirrored move identically (the random roll comes from the duel's seeded random, not `math.random`). Pinned by: T2
2. RF2: A charge move (two turns) copied -> decide: refused, or resolved as its hit only; never leave the user in a charge state. Pinned by: T2
3. RF3: A field move (arena field) copied -> the field applies once, as if the user cast it. Pinned by: T2
4. RF4: Mirror of a move whose effect targets "self" with a status the user cannot have -> no error. Pinned by: T2

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (2.4). The id travels as the `act` message's `mv`, already wire data; duels need the same addon version on both sides, so the item ships in a release and the id is never renamed or reused
- [x] Stored data: no schema change; a new id in `db.caught.items` (`Items.SanitizePersisted` already accepts every catalog id)
- [x] Trust model: n/a, items are local; the opponent's client validates the action with the same `usable` (both clients check)
- [x] Localization: name and effect as `Text["..."]` in the catalog, keys in `Locales/deDE.lua` (shop and items block)
- [x] Load order: n/a, no new file
- [x] Packaging: n/a, no new file
- [x] UI layout: the duel Items menu (`UI/DuelView.lua`) lists every owned battle item: check that up to 9 battle items fit without overlap (pure layout + overlap test)
- [x] 3D models: n/a
- [x] Tests: `tests/test_duel.lua` (copy, self effects, boss move, charge, field, both refusals), `tests/test_duel_view_model.lua` (`PLANS.mirror`), catalog guard
- [x] Docs: README item list, CHANGELOG `## Unreleased`, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-16: one feature per item from the 11-item plan (user asked to create a feature for each); prices and effects as planned in that conversation.
- 2026-12-16: Copied moves use the user's attack and level, so a weak companion cannot borrow a boss's full damage.
- 2026-12-16: `mirrorOnce` blocks two shards in a row per side, so two players cannot bounce one boss move forever.
- 2026-12-17: Built with 150-160 in one go (user, 2026-12-17).
- 2026-12-17: Charge moves: refused with `nothingToMirror` (default). Base moves can be mirrored (default).
- 2026-12-17: `mirrorOnce` is the per-side `lastItem` (the item of the side's last action), set by `Duel.Apply` for every action.
- 2026-12-17: DEVIATION: R3: after a skipped turn (stun, sleep) the opponent keeps its last move, so the shard can still copy it (`lastMove` is only cleared by an item or a switch). R4: the refusal reuses `repeat` instead of a new `mirrorOnce`.

## Open questions
- Charge (two-turn) moves: refuse or resolve the hit only? Default: refuse with `nothingToMirror`. (needs: user)
- Base moves (Attack, Block) mirrorable? Default yes (cheap shard waste is the player's choice). (needs: user)
