# 148 Guild companions page text fits: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:07 | PLAN | Feature created
- Did: scaffolded `features/148-guild-companions-page-text-fits/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:11 | PLAN | Spec filled
- Did: goal, requirements, design (code read: files and lines named in spec.md), tasks, review focus, checklist
- Result: plan ready; split from one request of 10 GuildGames topics into features 139-148
- Evidence: spec.md
- Next: T1 once the user has seen the plan

## 2026-12-16 13:34 | DECISION | Build now, in-game shots at the end
- Did: user asked for the next 4 features; 148 is 147's sibling (text fits its box)
- Result: built and tested offline; the EN/DE shots join the in-game checks at the end of the chain
- Evidence: spec.md Decisions
- Next: T1

## 2026-12-16 13:34 | BUILD | T1 guild layout and overlap test
- Did: `Panel.GuildLayout()` (UI/AzeCaughtPanel.lua); test_load "guild companions page does not overlap ...". Today's
  rects (READ-ONLY): the 88 px level text ("TLevel 123 (+45)") ran into the 76 px owner box; the 108 px preview name,
  centred over the model at x 246, reached x 192-300 (into the list, past the page edge); the model touched the list
- Result: the new rects pass: 2 px apart per layer, 4 px inside the page, row columns inside the row and left of the
  slider, badges below the model
- Evidence: `luajit tests/run.lua` -> 714 passed, 0 failed (with the compact count test)
- Next: T2

## 2026-12-16 13:34 | BUILD | T2 icons with numbers, FitText, widgets from the rects
- Did: rows with TLevel and hearts icons + `Model.CompactCount` numbers (Core/View/Model.lua); FitText on rank, owner,
  numbers, winner line, empty text; winner, list, empty text, model, preview name and badges placed from the layout;
  `Panel.BuildStatBadges(panel, rects)`; test_azecaught "compact counts fit four characters" (a negative rounding bug
  found and fixed by it: -12 gave -13)
- Result: 715 passed
- Evidence: `luajit tests/run.lua` -> 715 passed, 0 failed
- Next: deploy, docs

## 2026-12-16 13:34 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames`; verify.md; doc.md; CHANGELOG; README; INDEX
- Result: R3, RF2 OFFLINE; R1, R2, R4 OFFLINE for the rects, the look and icons in game; R5, RF1, RF3 READ-ONLY
- Evidence: "GuildGames-Dev: 121 files, 2 written, 0 removed"; /reload is enough
- Next: in-game shots EN/DE (verify.md checklist) at the end of the chain
