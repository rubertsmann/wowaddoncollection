# Survivor path menu for every ability

Status: draft (WoW check open) | Since version: <next release> | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Survivor abilities can have split paths: two variants that change how the ability plays (a sidegrade, not a power
step). A path menu opens at tower levels 9, 17, 25, ... and takes turns with the element menu (5, 13, 21, ...). You pick
an owned ability, then one of its paths; from then on the ability is "Ability - Path" for the rest of the run. With no
ability left to take a path the menu is skipped with a red X over the tower.

## How to use
- UI: Survivor arena (`/gg` -> Survivor) and the skills page's Play tab (`docs/survivor-skills.html`, `#play`, `#game`).
  Step 1 "Choose a path": a gold tile per owned ability with open paths (hover: its paths). Step 2
  "<Ability>: choose its path": one card per path, Back returns to step 1. The run pauses while the menu is open.
- Commands: none.

## How it works
- Data (SavedVariables): no change; the run lives in memory (`run.paths`, `run.pathPrompt`, `run.pathDue`).
- Messages: no change.
- Modules: rules in `survivor/src/rules/{data,rules,types}.ts` -> generated `Core/Minigames/Survivor.lua`
  (`Survivor.PATHS`, `PATH_BY_KEY`, `PathLevel`, `PathAbilities`, `PathBack`, `PromptKind`, prompt constants
  `PROMPT_FIRST`/`PROMPT_EVERY`/`PROMPT_ORDER`); events `path` and `pathSkip`. WoW display in
  `UI/SurvivorArena.lua` (`PATH_TEXT`, `AbilityName`, `PathLayout`, `Back`, skip X); browser display in
  `survivor/src/web/play.ts`; skills page lines in `tools/survivor_skills_page.lua` (`PATH_SUMMARY`).
- Migrated paths: vitality -> heartwood / colossus, undying -> phoenix / eternal (no longer upgrade cards).
- New paths: skill `guildgames-survivor-new-path`; designs in feature 189.

## Localization
Path names and texts through `Text[...]` in `PATH_TEXT`; titles "Choose a path" and "{ability}: choose its path"
in `Locales/deDE.lua`. Only keys are kept in the run state.

## Limits and known issues
- The WoW card face is 54 px wide: it shows the path name only ("Heartwood") under the ability icon; hover title,
  menu title and HUD hover show "Ability - Path".
- Only vitality and undying have paths so far; most path menus are skipped until feature 189 adds more.
- WoW display not yet checked in game (verify.md Q1-Q8).

## Changelog line
- Survivor: split paths get their own menu at levels 9, 17, 25, ...; abilities show as "Ability - Path".
- Player line (`Core/Data/ChangeLog.lua`, English, <= 90 characters, no `|` codes): New path menu: give vitality
  or undying a split path at levels 9, 17, 25.
