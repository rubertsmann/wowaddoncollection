# B012 Trainers table lists a trainer twice: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-04 10:14 | REPORT | Bug created
- Did: scaffolded `bugs/B012-trainers-table-lists-a-trainer-twice/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-04 10:16 | REPRO | two rows for the fishing trainer, from the dev SavedVariables
- Did: read db.found of the dev SavedVariables: npc 14740 has 1229745:t (index: skill line 2943, Fishing) and 7731:t (not in the index)
- Result: the Fishing row and a "?" row are two groups of collectTrainerRows (feature 073, its R2)
- Evidence: ProfessionShare-Dev.lua found.<finder>.f (names not copied)
- Next: failing test

## 2026-12-04 10:16 | ROOTCAUSE | the "?" group is a separate row beside the known profession
- Did: Core/View/Model.lua collectTrainerRows groups by npc + recipe profession; unknown entries form "<npc>#?"
- Result: confirmed
- Evidence: tests/test_trainers_table.lua new test FAIL "a trainer teaches one profession: no ? row beside it: expected nil, got table"; suite 513 passed, 5 failed
- Next: merge the "?" group into the trainer's one known profession

## 2026-12-04 10:16 | FIX | merge the unknown entries into the trainer's profession
- Did: collectTrainerRows merges a "?" group into the npc's single known row (recipes, skills, earliest finder, place); feature 073 R2/RF2, doc, verify updated
- Result: one row per trainer; "?" only for a trainer without a known profession
- Evidence: luajit tests/run.lua -> 518 passed, 0 failed
- Next: user /reload, Misc Items -> Trainers: the fishing trainer once (Fishing, 2 recipes); then close B012 as fixed

## 2026-12-04 10:21 | CLOSED | confirmed in game
- Did: Fixed in 2.3.0, status fixed (bug.md, INDEX)
- Result: closed
- Evidence: user: "works fine" (2026-12-04)
- Next: none
