# B023 Looting a recipe in a dungeon shows a secret value error: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-19 22:19 | REPORT | Bug created
- Did: scaffolded `bugs/B023-looting-a-recipe-in-a-dungeon-shows-a-secret-value-error/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-19 22:19 | TRIAGE | report filled from feedback and the live journal
- Did: read the synced feedback records and the live ProfessionShare journal; quoted the report in bug.md
- Result: a guild member on 2.16.1 reports a Lua error in a dungeon; the user's own journal has two discovery.loot errors at 01:25 on 2.16.1
- Evidence: evidence/journal.txt
- Next: root cause in Api.LootRecipeItems

## 2026-12-19 22:19 | ROOTCAUSE | GUID compare on secret values in the loot reader
- Did: read Api.LootRecipeItems, DiscoveryReaders LOOT_OPENED, LibGuildSync Log.RunProtected / WriteException
- Result: Api.lua:1653 `UnitGUID(unit) == guid` throws on secret GUIDs inside instances; the loot read aborts and the error reaches the client error handler (popup); status confirmed
- Evidence: journal stack Api.lua:1653 <- DiscoveryReaders.lua:165; Log.lua:137 calls geterrorhandler()
- Next: regression test stubbing secret GUIDs (FAIL first), then skip the name lookup when either GUID is secret (issecretvalue) and keep the drop; check Api.lua:1711 and :1753 at the same time

## 2026-12-19 23:05 | NOTE | second occurrence in Scholomance, loot GUID readable
- Did: read the live journal after the user's /reload (ProfessionShare saved 23:04)
- Result: the same Api.lua:1653 error at 23:01:17 in Scholomance (i289); 6 s later drops.lootp counted a loot with npc 1853 parsed from GetLootSourceInfo, so the loot source GUID was readable there and the secret side is most likely UnitGUID("target"/"mouseover"). GuildGames was disabled for this character (AddOns.txt), so it plays no part in this error
- Evidence: evidence/journal.txt (second occurrence)
- Next: regression test with UnitGUID returning a secret (FAIL first), then guard both sides of the compare with issecretvalue and keep the drop

## 2026-12-19 23:27 | TEST | regression test fails before the fix
- Did: added `tests/test_loot_secrets.lua` (secret target GUID, secret target name, secret loot source, readable target)
- Result: 2 FAIL on the 2.16.1 code, 745 passed
- Evidence: `FAIL ... a secret target GUID is not compared, the drop stays without a name` / `test_loot_secrets.lua:51: values differ: expected nil, got Gandling`
- Next: guard the compare

## 2026-12-19 23:31 | FIX | readable() guard on loot and npc GUID/name reads
- Did: `Core/Game/Api.lua` local `readable`; used in `Api.LootRecipeItems`, `Api.LootSlots`, `Api.TalkingNpc`; CHANGELOG Unreleased line; deployed (`python tools/pipeline/deploy.py professionshare`)
- Result: `747 passed, 0 failed`; status verifying
- Evidence: test run above; deploy `ProfessionShare-Dev: 108 files, 1 written, 0 removed`
- Next: user loots a recipe from a targeted creature in a dungeon with the fixed build (no popup, drop counted), then release as 2.16.2
