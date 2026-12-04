# 073 Trainers table: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-04 10:05 | PLAN | Feature created
- Did: scaffolded `features/073-trainers-table/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-04 10:10 | DECISION | found trainers only, a Misc mode with a Professions menu
- Did: asked the scope; the user chose "Found trainers only" (no static list of every trainer); spec.md R1-R7, RF1-RF5
- Result: dataset trainers included too (none shipped yet); menu counts trainers per profession
- Evidence: spec.md Decisions
- Next: tests first, then Model, MiscTables, Window

## 2026-12-04 10:10 | BUILD | T1-T4 model, mode, window, locales
- Did: Core/View/Model.lua BuildTrainerRows, TrainerRecipes, TrainerProfessionChoices; Core/View/MiscTables.lua mode
  "trainers"; UI/Window.lua: the 072 filter helper now takes a choices function (createCheckboxFilter), Trainers
  Professions menu, row filler + tooltip, detail, empty and count texts; Locales/deDE.lua 7 strings;
  tests/test_trainers_table.lua (7 tests)
- Result: offline suite green
- Evidence: luajit tests/run.lua -> 517 passed, 0 failed (baseline 510 passed, 0 failed)
- Next: docs, deploy

## 2026-12-04 10:10 | DOC | doc.md, README, CHANGELOG (Unreleased), docs/status.md, INDEX verifying
- Did: documented; verify.md filled
- Result: status verifying; R1 in game, R4 menu, R5 display are NOT-VERIFIED
- Evidence: verify.md
- Next: user runs the in-game checklist in verify.md (dev build deployed, /reload), then set done

## 2026-12-04 10:16 | DEVIATION | R2 changed by bug B012
- Did: an entry the recipe index does not know now counts for the trainer's one profession instead of a "?" row
- Result: spec R2, RF2, doc.md, verify.md updated
- Evidence: bugs/B012-trainers-table-lists-a-trainer-twice/bug.md; suite 518 passed, 0 failed
- Next: user runs the in-game checklist (and the B012 check), then set done

## 2026-12-04 10:21 | DONE | checked in game by the user, released in 2.3.0
- Did: verify.md in-game rows IN-GAME; status done (INDEX, spec, doc, docs/status.md)
- Result: done
- Evidence: user: "works fine" (2026-12-04)
- Next: none
