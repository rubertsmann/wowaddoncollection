# 095 Companion duels: battle items: spec

- Status: done
- Created: 2026-12-09
- Target version: 1.5.0 (if it slips, 094's Items button stays greyed "No battle items")
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Depends on: 090, 091, 094 (T0: model view normalization).

## Goal
Shop items that can be used in a duel from the Items menu, built on the same effect helpers as moves.

## Requirements
- R1: New item kind `battle` in `Items.CATALOG`; its duel effect is `DuelMoves.ITEMS[<item id>]`, registered with
  `DuelMoves.RegisterItemEffect` (same context helpers as moves; name, effect line and icon from the catalog entry).
  Outside a duel the inventory refuses it (`duel`).
- R2: First items, new shop group `duel` ("Duel items", after `arena`), default stack (`Items.MAXIMUM_STACK`):
  - `healingDraught` Healing Draught, 20 AzeCoin: heals 35% of the active companion's maximum health; refused at full
    health (`full`, turn not used).
  - `smellingSalts` Smelling Salts, 40 AzeCoin: revives a fainted team member (`slot`) at 25% (`context.Revive`); it
    stays on the bench. Using it opens the team list with only the fainted members selectable.
  Price check: a weekly goal task pays 30-60 AzeCoin, so a full set of 3 uses costs about one task.
- R3: Using an item uses the turn; the item is removed from the inventory when my client's session applied the action
  (`Session:Submit` returned ok: `Duel.Apply` succeeded and the `act` went out in the same call); a refused action
  keeps it.
- R4: At most `Duel.ITEMS_PER_FIGHT` (3) item uses per side; the opponent's client checks the count (inventory itself
  is self-reported, trust model).
- R5: The Items menu lists owned battle items with counts; none owned -> "No battle items".
- R6: `.claude/skills/guildgames-new-item/SKILL.md` gets the `battle` kind (fields, effect registration, test) and its
  economy table is brought to AzeCoin (it still lists gold); `guildgames-new-move` links to it.

- R7: Clean UI (`docs/ui-rules.md`). The Items menu is a row of bag-slot style item icons with count badges; none
  owned: one greyed bag icon (tooltip "No battle items"). Smelling Salts' target pick shows the team as round portraits (`PetView.Portrait`,
  094 T0: 3D `portrait` views with the fallback icon, journal area `duel`),
  only fainted ones selectable. Animations via 094 R12: Healing Draught green bubbles + heal, Smelling Salts a gold
  ring + revive.
## Non-goals
- Items that change the opponent's inventory, capture items in duels.

## Design
- 3D models: only the target pick's portraits, built with `PetView.Portrait` (094 T0); no model setup of its own.
- Files touched: `Core/Minigames/Items.lua` (group `duel`, kind `battle`, `EFFECTS.battle` refuses outside a duel),
  `Core/Minigames/DuelMoves.lua` (`RegisterItemEffect` takes name/effect/icon from the catalog, `target = "fainted"`,
  `FaintedSlots`, the two effects), `Core/View/DuelModel.lua` (refusal texts `noItems`, `full`, `fainted`),
  `UI/DuelView.lua` (Items menu, target pick, `UseItem`/`UseTarget`, consume after the submit), `UI/ShopView.lua`
  (battle items: no Use button, a hint), `Locales/deDE.lua`, tests (`test_duel`, `test_duel_remote`, `test_items`,
  `test_load`, `test_duel_view_model`), both skills, README, CHANGELOG.
- `Core/Minigames/Duel.lua` was not changed: the `item` action and the per-fight count were already in 090.
- Data shape change: new item ids in `db.caught.items` (existing shape). Message shape change: `act` with
  `{k = "item", id}` (091 already reserves it; ids are wire data).

## Tasks
- [x] T1 (S): item effect registry + `item` action in the engine. Verify: test_duel "item heals", "revive", "limit 3", "unknown item".
- [x] T2 (S): catalog entries + guard. Verify: test_items.
- [x] T3 (M): Items menu in the battle view, consume on apply. Verify: in-game step with `/ggd duel bot` (the bot never uses items).
- [x] T4 (S): skill updates. Verify: dry run in log.
- [x] T5 (S): items row in `DuelView.Layout` (overlap test), effect plans for both items. Verify: test_load, test_duel_view_model.

## Review Focus
1. RF1: my client refuses the item action (count, `full`, no fainted member) -> the item is kept; a duel that ends as
   desync after the `act` was sent -> the item is gone (it was used). Pinned by: T3
2. RF2: revive with no fainted member -> refused, turn not used. Pinned by: T1
3. RF3: a peer that sends a 4th item use -> desync end, not applied. Pinned by: T1

## Cross-cutting checklist
- [x] UI layout: `docs/ui-rules.md` (no overlap: layout rects + overlap test per state; icons first, text in tooltips).
- [x] Protocol: covered by 091's `act` (item ids additive per version; same-version gate).
- [x] 3D models: `PetView.Portrait` only (094 T0); guard test passes.
- [x] Stored data: existing `items` table. - [x] Trust model: per-fight count checked. - [x] Localization.
- [x] Load order: unchanged. - [x] Packaging: n/a. - [x] Tests. - [x] Docs.

## Decisions
- 2026-12-09: items reuse the move effect helpers (one effect system).
- 2026-12-09: user: use Healing Draught and Smelling Salts.
- 2026-12-10: prices 20 / 40 AzeCoin, own shop group `duel`, ids `healingDraught` / `smellingSalts`, full-health refusal,
  revive stays on the bench, consumed on local apply; target 1.5.0.
- 2026-12-10: user: clean UI is a priority: nothing may overlap, not even a little; icons first, text in tooltips (`docs/ui-rules.md`). Items as bag-slot icons with count badges, item animations (R7).

- 2026-12-10: user: model views normalized first (094 T0); the target pick uses `PetView.Portrait`.
- 2026-12-10: no `duelEffect` field: the effect registry is keyed by the item id (already the wire id), so an item and
  its effect cannot point at different ids; a guard test checks both directions.
- 2026-12-10: the item is taken after the session accepted the action (same call that sends the `act`), not before:
  a refused submit then never needs a refund.
- 2026-12-10: Back in the target pick returns to the Items menu; Healing Draught's icon is `INV_Potion_54`, Smelling
  Salts' `INV_Misc_Dust_02` (in-game check).

## Open questions
- none (answered 2026-12-09)
