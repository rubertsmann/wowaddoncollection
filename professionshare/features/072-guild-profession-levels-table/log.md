# 072 Guild profession levels table: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-04 08:56 | PLAN | Feature created
- Did: scaffolded `features/072-guild-profession-levels-table/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-04 09:03 | DECISION | Misc mode, two checkbox menus, built in one go
- Did: spec.md filled (R1-R7, RF1-RF5); a "Professions" mode of Misc Items, separate Players / Professions menus
- Result: user called it a mini feature and asked to build it; no separate plan review (logged under Decisions)
- Evidence: spec.md Decisions
- Next: tests first, then Model, MiscTables, Window

## 2026-12-04 09:03 | BUILD | T1-T4 model, mode, window, locales
- Did: Core/View/Model.lua BuildProfessionLevelRows + ProfessionLevelChoices; Core/View/MiscTables.lua mode "professions";
  UI/Window.lua menus (90/110 wide to clear the Columns menu at 780 px), row filler, icons, texts; Locales/deDE.lua 11 strings;
  tests/test_profession_levels.lua (7 tests)
- Result: offline suite green
- Evidence: luajit tests/run.lua -> 510 passed, 0 failed (baseline 503 passed, 0 failed)
- Next: docs

## 2026-12-04 09:03 | DOC | doc.md, README, CHANGELOG (Unreleased), docs/status.md, INDEX verifying
- Did: documented the mode; verify.md rows filled
- Result: status verifying; R1/R6/RF5 and the menus are NOT-VERIFIED (in game)
- Evidence: verify.md
- Next: user runs the in-game checklist in verify.md (deploy with powershell tools/deploy.ps1), then set done

## 2026-12-04 10:03 | DONE | checked in game by the user
- Did: verify.md R1, R3 menus, R6, RF5 set IN-GAME from the user's report; R7 fallback accepted (no menu-less client on Forever)
- Result: status done (INDEX, spec, doc, docs/status.md); not committed yet
- Evidence: user: "looks good and works fine" (2026-12-04)
- Next: commit with the next feature or release when the user asks

## 2026-12-04 10:21 | NOTE | released in 2.3.0
- Did: INDEX and doc.md version set to 2.3.0
- Result: shipped with 073
- Evidence: release commit
- Next: none
