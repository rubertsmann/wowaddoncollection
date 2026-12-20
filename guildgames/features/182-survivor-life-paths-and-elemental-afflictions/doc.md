# Survivor life paths and elemental afflictions

Status: verifying | Since version: next GuildGames minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Vitality, undying and the bramble ring are worth taking: vitality grows with the tower level, undying is safe for
longer and fills the overgrowth shield, the bramble ring roots a monster once. Two split upgrade paths (heartwood or
colossus after vitality, phoenix or eternal after undying) give each a direction. At tower level 5 and every 8 levels
the run pauses for an element menu: 3 elements, then the attack or offensive passive (thorns, deflect, revenge) that
carries it for the rest of the run.

## How to use
- UI: `/gg` -> Survivor. After the level-up card of a prompt level: click an element card, then an ability tile
  (hover for what it does to that ability); the arrow icon under the tiles goes back to the elements. HUD icons with an
  element wear a ring in its colour; hover them for the element line.

## How it works
- Data (SavedVariables): none. Run fields only: `run.elements` (ability -> element), `run.elementPrompt` (open menu),
  `run.elementDue`, `run.elementBank`, `run.undyingReady` (replaces `undyingUsed`).
- Messages: no change.
- Modules: `Core/Minigames/Survivor.lua` (`MaxHealth`, `ELEMENTS`, `ELEMENT_EFFECTS`, `ElementDue/Targets/Offer/Back`,
  the menu inside `Choose`, one `applyHit` for every hit, `burn`, `chill`, `arc`, `quake`, `push`);
  `UI/SurvivorArena.lua` (`ELEMENT_TEXT`, `ElementLayout`, tiles, Back icon, HUD rings, element effects);
  `UI/Window.lua` (the `back` icon kind).
- The element menu lives in `run.choices` (step 1 `pick = "element"`, step 2 `pick = "target"`), so the pause and every
  driver of a run (bots, sim, tests) work unchanged; Back is its own call, never a card.

## Numbers (tuned with tools/survivor_sim.lua)
- Vitality +25 a level and +1 a level per tower level; heartwood +12% maximum health a level; colossus +6% damage per
  100 maximum health a level; phoenix 50% of maximum health a level (radius 70 x reach, push 40 px); eternal 150 / 120 / 90 s.
- Frost chills to 70% speed and never on top of the nova slow (the first version, the nova slow itself, held runs open
  for 30 minutes). Shadow on attacks heals 0.5% of maximum health per kill (a share of the damage did the same).

## Localization
All new texts in `Locales/deDE.lua` (4 abilities, 4 changed descriptions, 6 elements x 6 lines, 2 titles).

## Limits and known issues
- Retribution, upgrades and defensive passives take no element.
- Icons of the new abilities and elements are checked in game only (verify.md checklist).

## Changelog line
- Survivor: elements on attacks and thorns/deflect/revenge every 8 levels; vitality, undying and bramble buffed; split
  paths heartwood/colossus and phoenix/eternal.
