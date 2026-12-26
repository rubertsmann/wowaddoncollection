# 203 Shop at the innkeeper: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 15:13 | PLAN | Feature created
- Did: scaffolded `features/203-shop-at-the-innkeeper/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 15:14 | PLAN | Plan written
- Did: read the Shop view, spellbook section, innkeeper flaps, companion box, panel tabs and tour; filled spec.md (R1-R10, T1-T6, RF1-RF5) and verify.md
- Result: plan ready, no code changed
- Evidence: n/a (tests not run)
- Next: when the user says to build: run the offline suite for the baseline, then T1

## 2026-12-26 15:16 | DECISION | The spellbooks move too
- Did: recorded the user's answer in spec.md "Decisions"
- Result: scope confirmed, the plan does not change
- Evidence: full suite before any work on this feature: 934 passed, 0 failed
- Next: when the user says to build: T1

## 2026-12-26 15:31 | BUILD | T1-T6 Shop window, flap, five tabs, tour tip, texts, docs
- Did: new UI/ShopWindow.lua; ShopView, InnkeeperTab, CompanionBox, Helpers, Window, AzeCaughtPanel, Tour, TourArrow, Catcher, DuelDev, deDE, both TOC files; tests in tests/test_load.lua; README, CHANGELOG, doc.md, skill guildgames-new-item
- Result: the refusal and duel-start rules are one helper shared by the box and the Shop
- Evidence: test_load 39 passed, 0 failed; test_store_and_locale 8 passed, 0 failed; test_tour 6 passed, 0 failed
- Next: full suite, deploy, then the in-game checklist (game restart: new file)

## 2026-12-26 16:05 | TEST | Full suite
- Did: whole suite on a snapshot of the tree, with 197 and 201 T1/T2 in it
- Result: green
- Evidence: "960 passed, 0 failed", survivor balance "1 passed, 0 failed"
- Next: the user's in-game checklist (game restart: new files)

## 2026-12-26 18:56 | NOTE | earlier deploy, logged late
- Did: `python tools/pipeline/deploy.py guildgames` ran between 16:07 and 16:08 on 2026-12-26
- Result: the dev copy had the state of that time; newer code needs a new deploy
- Evidence: "GuildGames-Dev: 137 files, 36 written, 0 removed"
- Next: deploy again after the test commands are in; restart the game (new files)
