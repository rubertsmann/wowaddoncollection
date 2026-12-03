# B011 Not learned recipe click overflows the stack

- Status: fixed
- Severity: S1
- Reported: 2026-12-03
- Found in: unreleased dev build, while verifying feature 069 (recipe discovery)
- Fixed in: 2.1.0 (found before release, same change as feature 069)
- Links: [log](log.md), [feature 069 verify](../../features/069-recipe-discovery/verify.md)

## Report
- Who saw it: the user
- Build / version: dev (2.0.0-dev plus feature 069, not committed)
- Where: Recipes tab, "Not learned" on, a grey (not learned) row clicked
- What happened (their words): "when i clicked on a non learned recipe i got this error" with
  `LibGuildSync/Log.lua:128: C stack overflow`, area `events.game`, "a game event handler failed (SPELL_DATA_LOAD_RESULT)";
  the stack repeats `Window.lua:1030` -> `Api.lua:476 SpellDescription` -> `Events.lua:600` -> `Window.lua:2975` -> `Window.lua:464`.
- Expected: the detail panel shows the recipe with "Nobody in the guild knows this recipe." and "Learn it from:" (feature 069 doc.md)
- How often: always for a not learned recipe whose spell has no description

## Reproduction
- Steps: Recipes tab, Not learned on, click a grey row.
- Offline repro: tests/test_load.lua "load: all TOC files run in order ..." (spell load answered inside the request).

## Root cause
`UI/Window.lua:463`: the detail panel decided "makes no item, show the spell effect" from the guild catalog only, so every
not learned recipe (not in the catalog) asked `Api.SpellDescription`. That found no text and called
`C_Spell.RequestLoadSpellData`, which the client answers with SPELL_DATA_LOAD_RESULT inside the call; the event redraws
the detail panel (`Window.lua:2975`), which asks again, without end.

## Fix
- Change: `UI/Window.lua` the panel reads `Model.RecipeDetails` (catalog, else the recipe index, which knows the crafted
  item); `Core/Game/Api.lua` `SpellDescription` requests a spell's load once per session, so a spell without text can no
  longer loop.
- Regression test: tests/test_load.lua (spell load answered inside the request: "expected 1, got 51" without the guard;
  pass with it).
- Protocol / schema: unchanged
- CHANGELOG: none (the code is unreleased; part of the recipe discovery entry)

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | without the guard "495 passed, 1 failed" (expected 1, got 51); with it "496 passed, 0 failed" | pass | 2026-12-03 |
| reported symptom gone | `/reload`, Recipes, Not learned, click grey rows | IN-GAME | user: "displayed correctly no errors shown" | pass | 2026-12-03 |

## Open questions
- none

## Accepted gaps
- none yet
