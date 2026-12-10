# B019 Abilities view shows creature type unknown: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-10 16:48 | REPORT | Bug created
- Did: scaffolded `bugs/B019-abilities-view-shows-creature-type-unknown/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-10 16:48 | FIX | TypeOf reads the seen-list entry
- Did: root cause and fix in `Core/Minigames/DuelAbilities.lua` (TypeOf); regression test in tests/test_spellbooks.lua
- Result: offline green
- Evidence: `luajit tests/run.lua` -> 518 passed, 0 failed
- Next: user checks the Abilities view after /reload

## 2026-12-10 17:51 | VERIFY | Fix released in 1.5.0
- Did: Fixed in 1.5.0 (bug.md, INDEX)
- Result: verifying
- Evidence: release commit of 1.5.0
- Next: user checks the Abilities view on 1.5.0, then fixed
