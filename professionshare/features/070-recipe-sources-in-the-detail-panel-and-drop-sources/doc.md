# Recipe sources in the detail panel and drop sources

Status: verifying | Since version: 2.2.0 (protocol 3.2) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every selected recipe in the Recipes tab shows where it is learned ("Learn it from"), not only the ones nobody knows.
Recipe items looted from a creature, an object or by fishing are recorded as drops and shared like the other found
sources.

## How to use
- UI: Recipes tab, select a recipe: "Learn it from:" under the crafters (or under "Nobody in the guild knows this
  recipe."): trainer / vendor with place and skill, recipe item, "Drops from {name}", "Found in {name}" / "Found in an
  object", "Fished up", "Learned elsewhere". As many lines as fit above the request controls; "+{n} more sources" and
  every source in the tooltip of the section.
- UI: Misc Items, Found recipes: drops are rows like the other facts.
- Nothing to click: the loot window is read when it opens.

## How it works
- Reader: `Core/Game/DiscoveryReaders.lua` `ReadLoot` on LOOT_OPENED; `Core/Game/Api.lua` `LootRecipeItems` reads each
  slot's link, keeps recipe items (item class 9), and the source GUID from `GetLootSourceInfo` (Creature -> `c`,
  GameObject -> `o`; none while `IsFishingLoot` -> `f`, id 0; none otherwise -> nothing). A creature's name only when it
  is the target or under the mouse. Item -> recipe: `RecipeOfItem` (dataset, name, crafted item; retried once when the
  item is not loaded).
- Data: `found[name].d[dropKey] = { at, m, x, y, n?, loc? }`, `dropKey = "<recipe>:<item>:<c|o|f>:<id>"`
  (`Core/Data/Discovery.lua`: `DropKey`, `ParseDropKey`, `SanitizeDrop`, `RecordDrops`, `DropInDataset`; Sources,
  History, ProvenRecipes, Compare, PruneCovered read `d`). Newest 200 per member.
- Dataset: source text `d:<item>:<c|o|f>:<id>`; `tools/recipe-dataset.lua` merges drops, the item -> recipe link and the
  creature's place and name.
- Protocol: docs/protocol.md section 23.

## Limits and known issues
- A creature looted without targeting it or hovering it is listed by its id ("Drops from #1234") until the dataset
  names it.
- Object names are not read (no client API for them from the loot window): "Found in an object" with the place.
- Loot from a container in the bags (a lockbox, a clam) gives no source and is not recorded.
- 2.1.0 members do not see drops.

## Localization
New deDE strings: "Drops from {name}", "Found in {name}", "Found in an object", "Fished up", "+{n} more sources",
"recipe item looted". Names: the finder's client language (`loc` kept), escaped.

## Changelog line
- Recipe sources for every recipe in the detail panel; recipe drops (creature, object, fishing) recorded and shared
  (protocol 3.2).
