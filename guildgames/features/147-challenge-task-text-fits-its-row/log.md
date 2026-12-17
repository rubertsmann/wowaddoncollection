# 147 Challenge task text fits its row: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:07 | PLAN | Feature created
- Did: scaffolded `features/147-challenge-task-text-fits-its-row/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:11 | PLAN | Spec filled
- Did: goal, requirements, design (code read: files and lines named in spec.md), tasks, review focus, checklist
- Result: plan ready; split from one request of 10 GuildGames topics into features 139-148
- Evidence: spec.md
- Next: T1 once the user has seen the plan

## 2026-12-16 13:27 | DECISION | Build now, in-game shots at the end
- Did: user asked for the next 4 features (after 169 and 171 the challenge chain was done; 147 is next because every
  new challenge row checks that its text fits)
- Result: built and tested offline; the EN/DE shots join the in-game checks at the end of the chain
- Evidence: spec.md Decisions
- Next: T1

## 2026-12-16 13:27 | BUILD | T1 layout and overlap test
- Did: `ChallengesView.Layout(rows)` (UI/ChallengesView.lua): title, time left, per row name/reward/bar/progress/check/
  book/circle, card heading/name/description/status/Start/rewards; test_challenges_ui "the panel layout has no
  overlapping parts ...". Today's hand-set rects (READ-ONLY): the circle Start (70x18 at the row's bottom right) covered
  the check icon (16 px right of the 200 px bar) and sat on the same spot as the book icon; the name had no word-wrap
  off, so a long name wrapped into the bar
- Result: the new rects pass: 2 px apart per layer, 4 px inside the panel, parts inside their row, bar or card
- Evidence: `luajit tests/run.lua` -> 712 passed, 0 failed
- Next: T2

## 2026-12-16 13:27 | BUILD | T2 widgets from the rects, FitText, tooltips
- Did: every widget placed from the layout; FitText 0.8 on name, reward, progress, time left, title, card heading, name,
  status, rewards; description 2 lines; card tooltip with every text; bar 200 -> 170 px; test "every text of a task row
  and the card keeps to its box ..."
- Result: 713 passed
- Evidence: `luajit tests/run.lua` -> 713 passed, 0 failed
- Next: deploy, docs

## 2026-12-16 13:27 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames`; verify.md; doc.md; CHANGELOG; INDEX
- Result: R2, RF3 OFFLINE; R1, R3, R4, RF2 OFFLINE for the rects, the look in game; RF1 in game
- Evidence: "GuildGames-Dev: 121 files, 2 written, 0 removed"; /reload is enough
- Next: in-game shots EN/DE (verify.md checklist) at the end of the chain
