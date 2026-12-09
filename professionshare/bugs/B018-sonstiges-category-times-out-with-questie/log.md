# B018 Sonstiges category times out with Questie: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-09 21:16 | REPORT | Bug created
- Did: scaffolded `bugs/B018-sonstiges-category-times-out-with-questie/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-09 21:22 | TRIAGE | Found recipes mode on prod data
- Did: read the stored Misc mode and counted the prod data (copy of SavedVariables in a scratch folder)
- Result: miscMode = "found"; 3780 found facts + 34 drops from 21 finders = 3814 rows
- Evidence: scratch count script: `ProfessionShareDB.found finders 21 facts 3780 drops 34`
- Next: check what Questie hooks, time the row build

## 2026-12-09 21:22 | HYPOTHESIS | Questie reads ProfessionShare data: dropped
- Did: grep of Questie, QuestieDB, QuestieTrace for hooks and replaced globals
- Result: nothing replaces C_Map/C_Item/spell lookups; QuestieTrace post-hooks GetItemInfo, C_Item.GetItemInfo and
  RequestLoadItemDataByID (returns at once for checked items)
- Evidence: QuestieTrace/Modules/Trackers/ItemInfo.lua hooksecurefunc lines 183-189
- Next: time FoundRecipeRows offline with the prod data

## 2026-12-09 21:22 | ROOTCAUSE | a full Misc rebuild per item event
- Did: offline timing with the harness + prod data; read the ITEM_INFO listener in UI/Window.lua
- Result: one build is cheap, but every GET_ITEM_INFO_RECEIVED (any addon's item load) rebuilt the whole tab at once;
  opening Found recipes requests ~525 item names, so ~525 full rebuilds of 3814 rows follow
- Evidence: `rows=3814 build=0.036s sort=0.034s itemName calls=525 mapName calls=3286`
- Next: regression test, then debounce

## 2026-12-09 21:22 | TEST | regression test fails before the fix
- Did: tests/test_load.lua: Found recipes shown, 50 ITEM_INFO events + one without id, count FoundRecipeRows calls
- Result: FAIL
- Evidence: `tests/test_load.lua:653: item data arriving rebuilt the Misc Items table on the spot: expected 0, got 51`
- Next: fix

## 2026-12-09 21:22 | FIX | debounced, only for missing items
- Did: Core/Game/Events.lua passes the item id; UI/Window.lua miscItemName + miscItemsMissing + availableTab OnUpdate
  (one redraw per second at most); CHANGELOG Unreleased line
- Result: offline suite green
- Evidence: `614 passed, 0 failed`
- Next: deploy the dev copy; the user opens Sonstiges (Found recipes) with Questie on and reports whether it freezes

## 2026-12-09 21:40 | NOTE | released in 2.7.1
- Did: release 2.7.1 (version bump, CHANGELOG, RELEASE_NOTES, dev copy redeployed)
- Result: offline suite green
- Evidence: `614 passed, 0 failed`
- Next: the user opens Sonstiges (Found recipes) with Questie on in 2.7.1 and reports freeze / no freeze; then fixed
