# Trainers table

Status: final | Since version: 2.3.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The Misc Items tab has a "Trainers" mode: every profession trainer a guild member has visited (and any the shipped
dataset names), one row per trainer and profession, with where it stands, how many recipes it teaches, the skill range
to learn them, who found it first and when.

## How to use
- UI: `/ps` -> Misc Items -> mode dropdown "Trainers".
- Click a column header to sort (default: Profession A-Z). "Columns" shows or hides Profession, Where, Recipes, Skill,
  Found by, When (When is off by default).
- "Professions" checkbox menu: check any number (the count is trainers per profession); nothing checked = all.
- The search box matches trainer, profession and place.
- Select a row: the recipes it teaches with their skill, under the table. Hover a row: the same list (at most 20 lines).

## How it works
- Data: reads the trainer facts `db.found[finder].f["<recipe>:t:<npc>"]` (skill `l`, time `at`) and places
  `db.found[finder].p[npc]` recorded by the discovery feature (069) when a member opens a training window, plus the
  `t:<npc>` sources and `npcs` of `Core/Data/RecipeDataset.lua`. Profession per recipe from `RecipeIndex`; an entry the
  index does not know (e.g. a skill rank) counts for the trainer's one profession; a "?" row only for a trainer whose
  profession is unknown. Only new facts are recorded, so one trainer's recipes may come from several
  finders: they are merged, and Found by is the earliest.
- `db.ui.trainerColumns` / `trainerSort`: column choice and sort (local). The profession filter lasts for the session.
- Messages: no change.
- Modules: `Core/View/Model.lua` (`BuildTrainerRows`, `TrainerRecipes`, `TrainerProfessionChoices`),
  `Core/View/MiscTables.lua` (mode, columns), `UI/Window.lua` (menu, row filler, tooltip, detail).

## Localization
New UI strings in enUS and deDE. Trainer names are as the finder's client showed them (the finder's language); peer
names are escaped.

## Limits and known issues
- Only trainers somebody opened are listed (no static list of all trainers, by the user's choice).
- The Recipes count is what the guild recorded: the first visitor records every recipe the trainer offers that is not
  known yet, but each member's found record holds at most 500 facts (`Discovery.MAXIMUM_FACTS`), so a member who has
  visited many trainers may not have recorded all of them.
- The Skill column sorts by the lowest skill of the row.

## Changelog line
- Misc Items "Trainers" mode: found trainers per profession with place, recipes, skill range and finder; sortable,
  profession filter.
