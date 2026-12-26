---
name: guildgames-new-item
description: Use when adding, changing, pricing or removing a GuildGames (AzeCaught) shop item (catch item, trap, booster, charm, care item, arena buff, game item, companion duel battle item), or when adding a new item kind or item group to the GuildGames shop and inventory.
---

# Adding a GuildGames item

Every item is ONE entry in `guildgames/Core/Minigames/Items.lua` `Items.CATALOG`. The Shop window (at the innkeeper), the Inventory tab and
the catch items at the target read the catalog; nothing else lists items. `tests/test_items.lua` "the catalog guard"
checks every entry, so a finished item is one whose tests pass.

## 1. Ask (one message, each with the default in brackets)
- English name and German name (Locales/deDE.lua).
- Group: an existing `Items.GROUPS` id [`catch`] or a new group (name EN + DE).
- Kind: `booster` (timed, global) | `trap` (instant on the target) | `charm` | `care` | `arenaBuff` | `runner` |
  `survivor` | `battle` (used from a companion duel's Items menu) | a new kind (say what it does and on what).
  Not here: `spellbook` items are generated, one per duel ability (section 4).
- Price in whole AzeCoin (see the economy table below).
- Care items act on one companion: `AzeCaught.CareItem(needs, now, uid)` (`context.uid` of `Items.Use`; without a uid
  the shown companion). Several companions can be active, so never write a care effect for "the active one".
- Kind fields: booster `duration` seconds and `boost` (what it boosts); trap `tier` (`normal` | `elite` | `rare` | `worldboss`), optional `noFight`,
  `otherFaction`.
- Battle items: what the effect does in the duel and when it is refused (section 3).
- Icon: an `Interface\Icons\...` path that exists in WoW Forever (ask the user to check in game when unsure).
- One-line effect text (EN + DE); `{seconds}` is replaced by the duration.

## 2. Change, in this order
1. `Items.CATALOG`: the entry. `id` is camelCase letters/digits, new, not in `Items.RETIRED`. Write `name` and `effect`
   as `Text["..."]` (the locale test finds keys only in that form).
2. Only for a new kind: `Items.EFFECTS[kind] = function(item, context) ... return true, result end` (or `nil, reason`;
   the item is only removed on success), the guard's kind checks in `tests/test_items.lua`, the refusal texts, and how
   the item is used in `guildgames/UI/CatchItems.lua` (the row at the target) and `guildgames/UI/ShopView.lua` (Use).
   A boost that something reads: add the read where it applies (example: `Items.CatchBoosted(now)` in
   `AzeCaught.OnDeath`; an arena buff would be read in `Core/Minigames/Arena.lua`).
3. Only for a new group: an `Items.GROUPS` entry (shown in that order).
4. `guildgames/Locales/deDE.lua`: every new `Text["..."]` key (the "-- shop and items" block).
5. `guildgames/tests/test_items.lua`: one test that uses the item (buy, use, its effect, one refusal).
6. `guildgames/README.md` item list and `guildgames/CHANGELOG.md` `## Unreleased`: one line.
7. Run `luajit tests/run.lua` in `guildgames/` (LuaJIT: `%LOCALAPPDATA%\Programs\LuaJIT\bin`). Done = `N passed, 0 failed`.
8. Before any in-game check, deploy yourself: `python tools/pipeline/deploy.py guildgames` from the repo root (the
   game runs a copy, so an undeployed change is not in it; `addon-pipeline` skill), then tell the user to `/reload`
   (a game restart after a TOC change).

## 3. Battle items (kind `battle`, group `duel`)
A battle item is used from the Items menu of a companion duel (`guildgames/UI/DuelView.lua`), never from the
inventory (`Items.EFFECTS.battle` refuses with `duel` unless the duel calls it with `context.duel`). Its duel effect is
one `DuelMoves.RegisterItemEffect({ id = <the catalog id>, usable = ..., resolve = ... })` at the end of
`guildgames/Core/Minigames/DuelMoves.lua`; name, effect line and icon come from the catalog entry.
- `resolve(context)` acts only through the context helpers (`Heal(share, slot?)`, `Revive(slot, share)`, `Damage`,
  `Boost`, `Block`, `Event`; a new helper is the `guildgames-new-move` skill).
- `usable(duelist, side, state, slot)` returns `true` or `nil, reason`; a new reason needs a line in
  `Model.DuelRefusalText` (`guildgames/Core/View/DuelModel.lua`) and deDE.
- `target = "fainted"`: the action names a fainted team slot; the view opens the round-portrait target pick first.
- The id is wire data (`act` message `mv`): duels need the same addon version on both sides, so a new battle item
  ships in a release; never rename or reuse an id.
- Rules the engine keeps: each use is the side's turn and comes before every move, after a switch (its tooltip says so); `Duel.ITEMS_PER_FIGHT` (3) per side and fight, checked by both
  clients; the item leaves the inventory only when the duel applied the action.
- Tests: `tests/test_duel.lua` (the effect and its refusals), the guard "every battle item has a duel effect"; the
  catalog guard in `tests/test_items.lua` checks the registration too. An effect animation needs a plan in
  `Core/View/DuelModel.lua` `PLANS` for each new event kind (`tests/test_duel_view_model.lua`).
- Outside a duel: a battle item with `wound = "heal"` or `wound = "revive"` also works on the companion the Abilities
  view shows (its Healing tab, `UI/AbilitiesView.lua`; `Items.UseOnCompanion`, refusals in `Items.WoundRefusal`, texts
  in `AbilitiesView.HealRefusalText`). Its effect line says both uses. It uses the duel's share
  (`DuelMoves.HEALING_DRAUGHT_SHARE`, `SMELLING_SALTS_SHARE`); a new healing item needs its own share and a branch in
  `Items.EFFECTS.battle`. Tests: `tests/test_healing_items.lua`, the Healing tab part of test_load.

## 4. Spellbooks (kind `spellbook`, group `spellbooks`, generated)
Never written by hand: `DuelAbilities` calls `Items.RegisterBook(ability)` for every ability when it loads (id
`Items.BookID(abilityID)` = `tome<AbilityId>`, name "Tome: <ability>", the ability's icon and description). A new
ability (skill `guildgames-new-move`) gets its book by itself. Books are `unlisted` (not in the Shop list; weekly task
rewards via `Items.Give` and the book shop at the innkeeper), have no Use button and are taught in AzeCaught > Abilities
(`Items.Use(id, { teach = { uid, slot }, busy })`). Price per rarity: `DuelAbilities.RARITIES[].bookPrice`.
Tests: `tests/test_spellbooks.lua`.

A plain new entry of an existing kind is a CHANGELOG line. A new kind, a new group or an effect on arena fights is a
feature: use the `feature-workflow` skill (spec, log, verify) around these steps.

## Rules
- Ids are stored in SavedVariables (`db.caught.items`, `db.caught.boosts`). Never rename or reuse an id. Removing an
  item: delete the entry, add its id to `Items.RETIRED`; `Items.SanitizePersisted` drops the stored counts.
- Items are local: nothing about them is sent to the guild. An item that changes what the guild sees (a published
  companion, an arena fight) needs a protocol decision in the feature spec first.
- Prices are base units: `50 * COIN` (COIN = 10000) = 50 AzeCoin, always whole AzeCoin (a test checks it).

## Economy (check the price against what an item can earn)
| Source | Amount (AzeCoin) |
|---|---|
| Catch reward | 2 at the best moment, up to 50 for a risky catch (`AzeCaught.CATCH_REWARD`, `MAXIMUM_REWARD`) |
| Weekly task (goal) | 30-60 each (`Core/Data/Challenges.lua`) |
| Guild board places 1-3 | daily 60 / 40 / 25, weekly 300 / 200 / 120 |
| Start grant | 20 |
| Care items | 1 each |
| Delicious Meat | 13: 20 s of sure catches (normal rewards still paid) |
| Magic Trap / Elite / Rare | 125 / 250 / 375: one catch without a fight |
| Final Trap | 2500, one owned: any rank incl. world bosses, never the own faction; `/gg gift` once per account |
| Charms | 75 each, owned once |
| Arena buffs | 63 (3 fights) / 25 (1 fight) |
| Healing Draught / Smelling Salts | 20 / 40 (battle items; a full set of 3 uses costs about one weekly task) |
| Spellbooks | 100 / 300 / 800 / 2000 by rarity (book shop); a book task pays one on top of its AzeCoin |

An item must not earn more on average than it costs (example: a booster that doubles rewards for 60 s costs more than
the rewards a fast player catches in 60 s).
