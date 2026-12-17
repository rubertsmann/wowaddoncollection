# 142 Pet view never closes option: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:07 | PLAN | Feature created
- Did: scaffolded `features/142-pet-view-never-closes-option/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:11 | PLAN | Spec filled
- Did: goal, requirements, design (code read: files and lines named in spec.md), tasks, review focus, checklist
- Result: plan ready; split from one request of 10 GuildGames topics into features 139-148
- Evidence: spec.md
- Next: user answers the Open questions in spec.md, then T1

## 2026-12-16 14:24 | DECISION | Built on the assumptions
- Did: open questions (pet view = minimal view; default off) kept as assumptions; the user asked for the chain with QA at the end
- Result: recorded in spec.md Decisions
- Evidence: spec.md
- Next: T1

## 2026-12-16 14:27 | DEVIATION | No UISpecialFrames edits
- Did: read `UI/PetView.lua` and `UI/Window.lua`: the pet view frame was never in `UISpecialFrames`, only the full window is
- Result: R2 already holds; the work is R4 (the full window's Escape / x leaves nothing on screen). Design updated in spec.md
- Evidence: `grep UISpecialFrames UI` (Window.lua build, no PetView entry)
- Next: T1, T2

## 2026-12-16 14:30 | BUILD | T1-T3 setting, return to the pet view, docs
- Did: `Core/View/Model.lua` (neverClose default false), `UI/PetView.lua` (Set key), `UI/Window.lua` (NoteFullHidden closed
  callback, `UI.CloseFull` for the x, `UI.SetMode` optional spot), `UI/AzeCaughtOptions.lua` (toggle + tooltip),
  `Locales/deDE.lua`, `tests/test_load.lua` (always open block), README, CHANGELOG
- Result: suite green; mutations caught (return disabled -> test_load failed; button at x 460 -> test_options_layout failed)
- Evidence: `luajit tests/run.lua` -> 739 passed, 0 failed
- Next: deploy, verify.md

## 2026-12-16 14:31 | VERIFY | Offline rows, deploy
- Did: verify.md filled; `python tools/pipeline/deploy.py guildgames`
- Result: R1-R5, RF1 OFFLINE; R2b, RF3 NOT-VERIFIED (in game); RF2 READ-ONLY
- Evidence: "GuildGames-Dev: 121 files, 5 written, 0 removed"; no TOC change, /reload is enough
- Next: DOC

## 2026-12-16 14:33 | DOC | doc.md, README, CHANGELOG
- Did: doc.md written; README minimal view paragraph; CHANGELOG line; INDEX and spec status verifying
- Result: docs match the code
- Evidence: features/142-pet-view-never-closes-option/doc.md
- Next: in-game checklist (verify.md) at the end of the chain, answer the two open questions, then done; next feature 143
