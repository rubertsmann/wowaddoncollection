# B018 Sonstiges category times out with Questie

- Status: verifying
- Severity: S1
- Reported: 2026-12-09
- Found in: live 2.7.0 (prod data)
- Fixed in: 2.7.1
- Links: [log](log.md)

## Report
- Who saw it: the user
- Build / version: live 2.7.0, Questie (with QuestieTrace) loaded
- Where: main window, "Sonstiges" (Misc Items) tab; the stored mode was "Found recipes"
- What happened (their words): "when i click on \"sonstiges\" there is a timeout, questie probably gathers the data of profession share"
- Expected: the tab opens without a freeze
- How often: on the prod data (3780 found facts + 34 drops from 21 finders); not seen on small data

## Reproduction
- Steps: prod SavedVariables, Questie loaded, open ProfessionShare, click "Sonstiges" (mode Found recipes)
- Offline repro: `tests/test_load.lua` :: "load: all TOC files run in order ..." (block "item data arriving ... never
  rebuilds the Misc Items table on the spot"): 50 ITEM_INFO events with the tab on Found recipes

## Hypotheses (not shown yet)
- H1 (dropped): Questie reads ProfessionShare data. Questie/QuestieTrace replace none of the functions the tab calls;
  QuestieTrace only post-hooks GetItemInfo / C_Item.GetItemInfo / RequestLoadItemDataByID (cheap, during a capture).

## Root cause
`UI/Window.lua` ITEM_INFO listener (was line 3219): every GET_ITEM_INFO_RECEIVED, for an item ANY addon loads, called
`refreshOffers()` at once, which rebuilds the whole Misc Items table. On Found recipes with the prod data one rebuild is
3814 rows (~3300 C_Map.GetMapInfo calls, a recipe name per row, a sort); opening the tab itself requests ~525 uncached
item names (recipe item sources), so the client answers with ~525 events, each a full rebuild: the frame runs for
seconds. Questie's own item loads fire the same event and add more rebuilds. Offline the build itself is cheap
(0.036 s build + 0.034 s sort in LuaJIT); the cost is the number of rebuilds.

## Fix
- Change: `Core/Game/Events.lua`: ITEM_INFO carries the item id. `UI/Window.lua`: the Misc Items tab names items
  through `miscItemName`, which remembers the items it could not name; an arriving item marks the tab stale only if it
  is one of them (or the id is unknown), and the tab's OnUpdate redraws at most once per second.
- Regression test: test_load block above; FAIL before ("expected 0, got 51"), pass after (614 passed, 0 failed)
- Protocol / schema: unchanged
- CHANGELOG: "Fixed: opening Misc Items (Found recipes) with a lot of guild data froze the game ..."

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | `614 passed, 0 failed` | pass | 2026-12-09 |
| reported symptom gone | dev build, Questie on, open Sonstiges on Found recipes, then each mode | NOT-VERIFIED | needs the user | | |

## Open questions
- Exact wording of the "timeout" (script ran too long? a Questie message?) (needs: user)
- Does the tab still hitch once per second while items keep arriving? (needs: game)

## Accepted gaps
- none yet
