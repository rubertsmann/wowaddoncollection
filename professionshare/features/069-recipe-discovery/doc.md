# Recipe discovery

Status: done | Since version: 2.1.0 (protocol 3.1) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The guild learns, by playing normally, which recipes exist on Forever and where they are learned. Trainers, recipe
vendors, recipe items in the bags and newly learned recipes are read without any click; only sources nobody knew yet are
recorded and shared with the guild. The Recipes tab can also show the recipes nobody in the guild knows yet ("Not
learned"), with where to learn them; Misc Items lists every found source ("Found recipes").

## How to use
- UI: Recipes tab, **Show** menu (checkboxes "Mine only" and "Not learned", each on or off; the label counts the ones on,
  "Show (2)"); "Not learned" is off by default. Not learned recipes are
  grey; the detail panel shows "Nobody in the guild knows this recipe." and "Learn it from:" with the sources, Request
  is disabled. "Mine only" + "Not learned": my professions only, recipes I do not know.
- UI: Misc Items, mode **Found recipes**: recipe, profession, source, place, found by, when; search; select a row for
  every known way to learn that recipe.
- Commands: `/ps recipes` (index state, found facts, dataset size), `/ps recipes rescan`.
- Dev: `/psd discovery` (or Dev tools menu "discovery") prints and stores the comparison (devChecks.discovery).
- Maintainer: `luajit tools/recipe-dataset.lua <SavedVariables files>` in the professionshare folder merges the found
  records and the members' recipes into `Core/Data/RecipeDataset.lua` (version + 1).

## How it works
- Three layers:
  1. **Recipe index** `db.recipeIndex` (`Core/Data/RecipeIndex.lua`, read by `Core/Game/RecipeIndexScan.lua`): every
     craftable recipe the client knows (name, skill line, crafted item, reagents, icon), read once 15 s after login in
     slices (adaptive 250-4000 ids per frame, paused in combat, resumes after a reload), again on a new client build or
     language. This client only, never sent. It does not prove a recipe exists on Forever.
  2. **Dataset** `Core/Data/RecipeDataset.lua` (generated): recipes proven on Forever, their sources, recipe item ->
     recipe, npc places and names per language.
  3. **Found records** `db.found[name]` (`Core/Data/Discovery.lua`): facts `recipe:kind:ref` (t trainer, v vendor,
     i recipe item, g learned elsewhere) with time, skill, place; npc places. Only facts neither the dataset nor any
     held record has; the newest 500 per member.
- Readers (`Core/Game/DiscoveryReaders.lua`): TRAINER_SHOW (every recipe service, filters switched on and restored,
  once per npc per session), MERCHANT_SHOW (recipe items -> v and i), BAG_UPDATE_DELAYED (new recipe items -> i;
  remembers items that left the bags), NEW_RECIPE_LEARNED (open trainer -> t, a recipe item that left the bags within
  6 s -> i, else g with the place). Item -> recipe: dataset, else the item name after its prefix against the index
  names (case, accents, spaces and punctuation ignored), else against the crafted items' names; the profession from
  the item tooltip decides between several; still several or none: no fact.
- Messages: `HELLO.drev`, `WANTD`, `FOUND` (docs/protocol.md section 22).
- Rows: "Not learned" adds proven recipes (dataset, found facts, members' records) whose profession the index knows
  and that have no row yet; details come from the catalog, else the index (`Model.RecipeDetails`).

## Localization
All new strings are in deDE. Recipe, item and map names come from the viewer's client; npc names are the finder's
(their language, `loc` kept) and escaped. Nothing localized is sent except the npc name.

## Limits and known issues
- A recipe the viewer's client index does not hold is not listed under "Not learned" (its profession is unknown there).
- A recipe item whose name matches no recipe and no crafted item stays unmatched until the dataset lists it (the learn
  reader then links it from the consumed item).
- The shipped dataset (version 1) holds only recipes members knew (source "k"); trainers, vendors and items come with
  the next dataset built from found records.

## Changelog line
- Recipe discovery: passive trainer / vendor / item / learned readers, found sources shared, "Not learned" toggle,
  "Found recipes" history, shipped recipe dataset (protocol 3.1).
