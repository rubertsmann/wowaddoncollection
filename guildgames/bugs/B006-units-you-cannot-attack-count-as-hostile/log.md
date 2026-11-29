# B006 Units you cannot attack count as hostile: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-29 09:06 | REPORT | Bug created
- Did: scaffolded `bugs/B006-units-you-cannot-attack-count-as-hostile/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-11-29 09:09 | ROOTCAUSE | UnitCanAttack 1/nil read as unknown, false folded to nil
- Did: compared the journal (`hostile=nil` for a friendly flight master and an enemy-faction player) with `Core/Game/Api.lua` UnitSnapshot
- Result: `hostile` could never be false; every `hostile == false` refusal was dead code
- Evidence: `tests/test_load.lua:1023: nil: cannot attack: expected false, got nil` (280 passed, 1 failed)
- Next: fix

## 2026-11-29 09:09 | FIX | UnitSnapshot reads UnitCanAttack with pcall, true/false unless secret
- Did: `Core/Game/Api.lua`; regression test in `tests/test_load.lua`; player GUID pinned for the Final Trap in `tests/test_items.lua`; CHANGELOG
- Result: friendly units are refused for throws and traps
- Evidence: `luajit tests/run.lua` -> `281 passed, 0 failed`
- Next: ships in 0.18.0; close after the user sees "Only hostile NPCs can be caught." on a friendly NPC

## 2026-11-29 09:12 | CLOSED | friendly NPC refused in game
- Did: user tried a trap on a friendly NPC in 0.18.0
- Result: refused; status fixed
- Evidence: user: "trap was tried on a friendly didnt work"
- Next: none
