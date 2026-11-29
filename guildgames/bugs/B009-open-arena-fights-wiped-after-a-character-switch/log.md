# B009 Open arena fights wiped after a character switch: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-29 21:47 | REPORT | Bug created
- Did: scaffolded `bugs/B009-open-arena-fights-wiped-after-a-character-switch/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-11-29 21:48 | ROOTCAUSE | arena sanitized with the last session's character as owner
- Did: found by the 060 plan scan; read AzeCaught.lua:1974, Arena.lua:585-628, :1166-1172
- Result: one own-side entry of another character fails the whole section; the repair empties ch/an/bt/co (paid wagers lost)
- Evidence: code read (READ-ONLY); no offline test yet
- Next: regression test in 060 T2; fix comes with 060 (per-character arena state)

## 2026-11-29 22:30 | FIX | fixed by feature 060 (state per character)
- Did: see features/060-saved-data-per-character/log.md
- Result: regression tests pass
- Evidence: luajit tests/run.lua -> "290 passed, 0 failed"
- Next: in-game check from verify.md of 060; then fixed

## 2026-11-29 22:59 | VERIFY | released in 0.19.0
- Did: switched characters in game on the dev build (user: "works fine"); release 0.19.0
- Result: the first character's 25 open arena entries survived a reload; the switch back to it is not on disk yet
- Evidence: GuildGames-Dev.lua 22:52 (inspect: 25 open arena entries on the first character)
- Next: read the save after the user is back on the first character: open arena entries still 25 -> fixed
