# B021 Looting blue items or recipes sometimes shows an error report: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-18 17:36 | REPORT | Bug created
- Did: scaffolded `bugs/B021-looting-blue-items-or-recipes-sometimes-shows-an-error-report/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-18 17:36 | TRIAGE | prod and dev journals have no error on the loot path
- Did: read the live SavedVariables (ProfessionShare.lua, .bak, -Dev.lua, .bak) and Logs/taint.log; read the loot path
  `Core/Game/Drops.lua` (RecordLoot, OnLootOpened, tooltip hooks), `Core/Data/ItemSources.lua`, `Core/Game/Api.lua`
  LootSlots/LootPlace, LibGuildSync `Log.RunProtected`/`WriteException`, and the 2.16.0 diff (b03c2fd..fee0888)
- Result: no ERROR line from 2026-12-16 15:01 to 2026-12-18 14:47 (2.11.0-2.15.0); caught errors are both logged and
  sent to the error handler, so the popup did not come from a protected handler in that window. Last save 14:55,
  game running now, so a 2.16.0 error would not be on disk yet. taint.log stale since 2026-11-16.
- Evidence: grep of the four SavedVariables for `ERROR`/`[drops`: only drops.incoming INFORMATION and old WARNINGs;
  dev: `drops.lootp a rare or better item I looted was counted :: itemID=22381 ... quality=1` (quest item, as designed)
- Next: BLOCKED on the user: error text (first lines), whose client, and a /reload after the next occurrence

## 2026-12-18 17:40 | BLOCKED | the error is still only in the running game
- Did: re-read the prod and dev SavedVariables after the user reported an error on an item drop
- Result: nothing new on disk: ProfessionShare.lua last written 14:55, -Dev.lua 14:36; the game runs since 17:22 and
  writes SavedVariables only on /reload, logout or exit
- Evidence: file times 14:55 / 14:36; process Wow started 17:22
- Next: the user types /reload (or logs out), then grep ProfessionShareDB.debug for ERROR after 17:22

## 2026-12-18 18:30 | ROOTCAUSE | secret creature name compared in Api.CreatureName
- Did: read the prod journal after the user's /reload (saved 18:28)
- Result: the item tooltip's "Drops in" line asks the creature name via a hidden unit tooltip; in tainted execution the
  name is a secret string and `creatureName ~= ""` (Api.lua:1054) raises; Log.Protected forwards it to the popup
- Evidence: evidence/prod-journal.txt (`ERROR [drops.tooltip] ... attempt to compare local 'creatureName' (a secret string value ...) (repeated 4 times)`)
- Next: regression test, fix in scanTooltip

## 2026-12-18 18:34 | FIX | secret tooltip lines read as empty
- Did: `Core/Game/Api.lua` scanTooltip checks `issecretvalue` per line; new `tests/test_tooltip_secrets.lua`; CHANGELOG Unreleased
- Result: FAIL before, pass after
- Evidence: before `tests/test_tooltip_secrets.lua:37: values differ: expected nil, got  secret` / `741 passed, 2 failed`; after `743 passed, 0 failed`
- Next: deploy the dev copy; in game: hover a blue item looted from a creature (combat/instance), no popup, no drops.tooltip ERROR

## 2026-12-18 18:40 | NOTE | the Dark Rune hover is the same error
- Did: the user asked whether the error on hovering the Dark Rune (Dunkelrune) was the same; read the prod journal
- Result: yes: looted 18:25:56 in Scholomance from creature 10502 (green, counted as a quest line item since 2.16.0),
  hovered 18:26:01 -> the same drops.tooltip ERROR x4. Affects every counted item (rare or better, or quest line item), not only blue
- Evidence: `DEBUG [drops.lootp] ... itemID=20520 place=i289:c10502 quality=2` then `ERROR [drops.tooltip] ... Api.lua:1054 ... (repeated 4 times)`
- Next: in game with the dev copy: hover a freshly looted Dark Rune / blue item in Scholomance, no popup

## 2026-12-18 18:39 | VERIFY | no popup on hover in the dev version
- Did: the user hovered the Dark Rune with the dev copy (scanTooltip secret check) loaded
- Result: no error; status fixed (regression test OFFLINE + symptom gone IN-GAME)
- Evidence: the user: "no error when hovering in the dev version"; dev SavedVariables last written 14:36, so no journal line on disk
- Next: ship with the next ProfessionShare release (CHANGELOG Unreleased line), then set Fixed in to that version
