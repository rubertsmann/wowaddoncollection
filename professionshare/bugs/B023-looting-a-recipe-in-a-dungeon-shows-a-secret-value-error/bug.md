# B023 Looting a recipe in a dungeon shows a secret value error

- Status: verifying
- Severity: S2
- Reported: 2026-12-19
- Found in: 2.16.1 (the same class of error as B021, whose fix covered only the item tooltip)
- Fixed in: 2.16.2
- Links: [log](log.md), related [B021](../B021-looting-blue-items-or-recipes-sometimes-shows-an-error-report/bug.md)

## Report
- Who saw it: a guild member (in-game feedback function, 2026-12-19 22:02), and the user's own live journal (2026-12-19 01:25, twice)
- Build / version: live 2.16.1
- Where: inside a dungeon ("Versunkene Stadt" in the reporter's words; the user's own errors also in an instance), at the loot window
- What happened (their words): "ich hatte lediglich vorhin einen Lua Fehler (im Dungeon Versunkene Stadt), ausgelöst
  durch ein AddOn. Keine Ahnung durch welches, alle AddOns mussten deaktiviert werden."
  (a Lua error in the dungeon, caused by some addon; all addons had to be disabled)
- Expected: looting never raises a Lua error; a value the client keeps secret is skipped, the drop is still counted
- How often: every loot window with a recipe from a creature inside an instance while that creature is the target or under the mouse

## Reproduction
- Steps: in a dungeon, kill a creature that drops a recipe, keep it targeted (or hover it), open its loot
- Offline repro: none yet (a test stubbing GetLootSourceInfo / UnitGUID to return values whose `==` throws can force it)
- Evidence: evidence/journal.txt

## Hypotheses (not shown yet)
- none

## Root cause
`professionshare/Core/Game/Api.lua:1653` (Api.LootRecipeItems): `UnitGUID(unit) == guid` compares the loot source GUID
(GetLootSourceInfo) with the target/mouseover GUID; inside an instance the client returns these as secret strings and
comparing them throws "attempt to compare a secret string value". The throw aborts the whole loot read
(DiscoveryReaders.ReadLoot via LOOT_OPENED, `Core/Game/DiscoveryReaders.lua:246`), so the drop is lost, and
Log.RunProtected -> Log.WriteException (`libguildsync/LibGuildSync/Log.lua:137`) hands it to the client error handler,
so the player gets a Lua error popup naming ProfessionShare.

## Fix
- Change: `Core/Game/Api.lua`: new local `readable(value)` (a string that `issecretvalue` does not report). `Api.LootRecipeItems`
  parses the loot source GUID only when readable, compares the target/mouseover GUID only when readable, keeps the unit
  name only when readable (the drop is kept without a name). The same guard on `Api.LootSlots` (loot source GUID before
  `:match`) and `Api.TalkingNpc` (npc GUID and name), the two other reads of the same kind.
- Regression test: `tests/test_loot_secrets.lua` (4 tests; `issecretvalue` stub marks the GUID UnitGUID returns as
  secret, or a secret marker name/source). FAIL before: "a secret target GUID is not compared ..." (`expected nil, got
  Gandling`) and "a secret target name is left out" (`expected nil, got secret`); after: `747 passed, 0 failed`.
- Protocol / schema: unchanged (the drop record's name was already optional)
- CHANGELOG: "Fixed: looting a recipe in a dungeon or raid no longer shows a Lua error ..." under Unreleased

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | `747 passed, 0 failed` (test_loot_secrets.lua) | pass | 2026-12-19 |
| reported symptom gone | loot a recipe from a targeted creature in a dungeon, no popup, drop counted | NOT-VERIFIED | needs the user | | |

## Open questions
- Is "all addons had to be disabled" the client's own prompt or the reporter's choice? (needs: reporter)
- Does the GuildGames / other-addon side play any part in the reporter's error? Her journal (after /reload) would show the exact line. (needs: reporter)
- Are the other GUID/name reads (`Api.lua:1711` Api.LootSlots, `Api.lua:1753` Api.TalkingNpc) safe with secret values? `:match` on them has not thrown in the journals so far; check while fixing. (needs: game)

## Accepted gaps
- none yet
