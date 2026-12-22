# B024 Viewing another player's professions stores their recipes as mine: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-22 19:01 | REPORT | Bug created
- Did: scaffolded `bugs/B024-viewing-another-player-s-professions-stores-their-recipes-as-mine/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-22 19:04 | ROOTCAUSE | the open window is read without asking whose it is
- Did: compared the affected record in the live SavedVariables with the older backup; read Api.GetOpenProfession and Scanner.Refresh
- Result: Enchanting 300 with 169 recipes was added next to two other primary professions, without a skill line id (the only such profession in the data)
- Evidence: received record went from recipes=128 to recipes=297 (+169); no Enchanting on it in the backup
- Next: failing test, then the fix

## 2026-12-22 19:04 | FIX | foreign windows are ignored
- Did: tests/test_foreign_profession.lua, Core/Game/Api.lua (OpenWindowIsForeign, asMyProfession), CHANGELOG.md
- Result: suite green
- Evidence: before "749 passed, 5 failed", after "754 passed, 0 failed"
- Next: user opens another player's linked profession with the dev build (bug.md Verification), then release

## 2026-12-22 19:12 | NOTE | dev command for the in-game check
- Did: UI/DevProbe.lua `/psd owner` (dev build only): prints and logs the ownership answers, scans, shows my stored values before and after
- Result: test added to tests/test_foreign_profession.lua, dev copy deployed
- Evidence: `luajit tests/run.lua`
- Next: user runs `/psd owner` on their own window and on another player's, then /reload

## 2026-12-22 22:37 | VERIFY | a linked window is recognised in game; second record affected
- Did: read the dev log of the user's `/psd owner` on another player's Enchanting; compared the live saved data again
- Result: IsTradeSkillLinked = true and the owner's name; nothing stored. A second guild member's record now also has a third primary profession without a skill line id
- Evidence: first record's Enchanting list went from 169 to 144 recipes (a player does not unlearn recipes, so two different windows were stored); the second record has 129
- Next: `/psd owner` on the user's own window and on another player's window of a profession the user has, then release

## 2026-12-22 22:41 | FIX | filter for data already stored or received
- Did: Core/Data/Store.lua (removeForeignProfessions, sanitizeStoredCharacter), 3 tests; dry run on the live saved data in memory
- Result: only professions without a skill line id are removed
- Evidence: before "756 passed, 2 failed", after "758 passed, 0 failed"
- Next: user checks the dev build (`/psd owner` on their own window, member list), then release

## 2026-12-22 22:48 | FIX | /ps books [send|clear]
- Did: Scanner.RenewMyRecord, the command in Core/Game/Events.lua, README, CHANGELOG, 2 tests plus the load test
- Result: a player can clear and resend their own books; other players' records are not touched
- Evidence: "760 passed, 0 failed"
- Next: user checks `/psd books`, `/psd books clear` and `/psd owner` on their own window, then release

## 2026-12-22 22:52 | FIX | one-time reset of my own recipe lists
- Did: Scanner.ResetBooksOnce / UnreadBooks, login step in Core/Game/Events.lua, deDE text, CHANGELOG, 2 tests
- Result: overwritten lists that look real are cleared too, without a guild-wide command
- Evidence: `luajit tests/run.lua` "762 passed, 0 failed"
- Next: user logs in with the dev build, sees the chat line, opens the professions; then release

## 2026-12-22 22:58 | VERIFY | own windows are read again in game
- Did: read the dev log after the user's `/psd books clear` and the one-time reset
- Result: three own windows filled their lists again; a linked window was ignored before that; released as 2.16.4
- Evidence: dev log 22:49:56 (clear), 22:54:13 to 22:54:17 (13, 2 and 42 recipes)
- Next: confirm on live that the two affected records are clean; another player's window of a profession the viewer has is still only tested offline
