# 141 Scrollable options panel: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:07 | PLAN | Feature created
- Did: scaffolded `features/141-scrollable-options-panel/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:11 | PLAN | Spec filled
- Did: goal, requirements, design (code read: files and lines named in spec.md), tasks, review focus, checklist
- Result: plan ready; split from one request of 10 GuildGames topics into features 139-148
- Evidence: spec.md
- Next: T1 once the user has seen the plan

## 2026-12-16 14:20 | BUILD | T1-T3 sections, scroll frame, test
- Did: `UI/AzeCaughtOptions.lua`: Options.SECTIONS/Layout/WheelOffset/BuildIcon, scroll frame (template or plain +
  wheel), content width on OnSizeChanged, OnShow to the top; `tests/test_options_layout.lua` (3 tests, recording stubs);
  CHANGELOG line
- Result: page height 696 from the sections; mutation (duels height 100) is caught
- Evidence: `luajit tests/run.lua` -> 739 passed, 0 failed (baseline 736)
- Next: verify, deploy

## 2026-12-16 14:22 | VERIFY | offline rows, deploy
- Did: verify.md R1-R4, RF1-RF3 OFFLINE; R2b in-game NOT-VERIFIED; deployed
- Result: `python tools/pipeline/deploy.py guildgames` -> "GuildGames-Dev: 121 files, 1 written, 0 removed"; no TOC change, /reload
- Evidence: verify.md
- Next: doc.md

## 2026-12-16 14:24 | DOC | doc.md, CHANGELOG
- Did: doc.md written; CHANGELOG Unreleased line; status verifying (spec + INDEX)
- Result: docs match the code
- Evidence: doc.md
- Next: in-game checklist in verify.md (scroll at UI scale 1.0 and smallest, screenshots to evidence/) at the end of the feature chain (user QA run), then done
