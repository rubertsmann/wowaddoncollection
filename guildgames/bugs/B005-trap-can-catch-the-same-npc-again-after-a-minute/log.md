# B005 Trap can catch the same NPC again after a minute: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-29 08:38 | REPORT | Bug created
- Did: scaffolded `bugs/B005-trap-can-catch-the-same-npc-again-after-a-minute/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-11-29 08:40 | ROOTCAUSE | TrapCatch only read the 60 s rolled mark
- Did: read Core/Minigames/AzeCaught.lua TrapCatch, Throw, ExpireThrows, Tried; UI/CatchItems.lua (only caller)
- Result: TrapCatch never read 	hrown (10 min); after olled expires a live NPC can be trapped again. UI hides it via Tried
- Evidence: 	ests/test_items.lua:160: still not trapped again a minute later: expected rolled, got table (277 passed, 1 failed)
- Next: fix in TrapCatch with AzeCaught.Tried

## 2026-11-29 08:40 | FIX | TrapCatch refuses NPCs AzeCaught.Tried reports
- Did: Core/Minigames/AzeCaught.lua TrapCatch uses AzeCaught.Tried; regression lines in 	ests/test_items.lua; CHANGELOG Unreleased line
- Result: second trap a minute later refused with "rolled", trap kept
- Evidence: `luajit tests/run.lua` -> `278 passed, 0 failed`
- Next: commit when the user asks; set Fixed in at the next release, then close (not reachable in play, no in-game check needed unless the user wants one)

## 2026-11-29 09:09 | NOTE | ships in 0.18.0
- Did: Fixed in set to 0.18.0 (bug.md, INDEX)
- Result: release commit follows
- Evidence: CHANGELOG 0.18.0
- Next: close (not reachable in play, no in-game check needed)

## 2026-11-29 09:12 | CLOSED | shipped in 0.18.0
- Did: status fixed; the in-game check is an accepted gap (never reachable in play)
- Result: closed
- Evidence: release commit 862c52d, `281 passed, 0 failed`
- Next: none
