# Guild profession levels table

Status: final | Since version: 2.3.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The Misc Items tab has a "Professions" mode: one row per guild member and profession with the skill (rank), its cap
(max), the number of known recipes and, as an optional column, the character level. Sort by any column and filter by
players and professions to see who has how much of what.

## How to use
- UI: `/ps` -> Misc Items -> mode dropdown "Professions".
- Click a column header to sort (numbers highest first, text A-Z; a second click flips it). Default: Skill, highest first.
- "Players" and "Professions" checkbox menus: check any number; nothing checked = no filter; "Show all" clears. The
  button shows how many are checked ("Players (2)"). The search box matches member and profession words.
- "Columns" menu: show or hide Profession, Skill, Max, Recipes, Level (Level is off by default).
- Click a row's icon to whisper that member. A capped skill (rank = max) is green; my own rows are green with `*`.

## How it works
- Data (SavedVariables): reads `db.chars[*].professions[*]` (`rank`, `max`, `recipes`) and `db.chars[*].level`; no new
  record field. `db.ui.professionLevelColumns` / `professionLevelSort` hold the column choice and sort (local only).
  The player and profession filters live in the window state for the session.
- Messages: no change.
- Modules: `Core/View/Model.lua` (`BuildProfessionLevelRows`, `ProfessionLevelChoices`), `Core/View/MiscTables.lua`
  (mode and columns), `UI/Window.lua` (menus, row filler, static profession icons by skill line id).
- One profession stored under different names (another client language) is one row and one menu entry
  (`Names.ProfessionKey`). A checked player or profession nobody has any more is ignored instead of hiding every row.

## Localization
New UI strings in enUS (source) and deDE. Profession names come from `Names.Profession` (the viewer's language); player
names are peer data, escaped before display.

## Limits and known issues
- A member whose ranks were never shared shows 0 / 0.
- Profession icons are static by skill line id; an unknown profession shows the question mark.
- Filters are not saved across sessions.

## Changelog line
- Misc Items "Professions" mode: every member's professions with skill, max and recipe count, sortable, with player and
  profession checkbox filters.
