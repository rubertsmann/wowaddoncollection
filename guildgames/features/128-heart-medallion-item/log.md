# 128 Heart Medallion item: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-15 07:53 | PLAN | Feature created
- Did: scaffolded `features/128-heart-medallion-item/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-15 07:55 | DECISION | Balance and scope
- Did: recorded the user decisions in spec.md: plain +1 heart (no restore-only rule), 200 AzeCoin, at most 2 bought per UTC day; split from 129 (kiss task) and 130 (hearts history)
- Result: spec filled, status in-progress
- Evidence: spec.md Decisions
- Next: T1

## 2026-12-15 07:58 | BUILD | T1-T4 item, daily limit, shop texts, docs
- Did: `AzeCaught.GiveHearts` (Core/Minigames/AzeCaught.lua); catalog entry `heartMedallion`, `EFFECTS.heart`, `BoughtToday`/`DailyLeft`, `daily` refusal, purchase counter, `caught.bought` sanitizer (Core/Minigames/Items.lua); refusal texts, "Left today" line, publish after use (UI/ShopView.lua); deDE keys; tests/test_heart_medallion.lua (5 tests), catalog guard `heart` kind + `daily`, price table (tests/test_items.lua); README, CHANGELOG Unreleased
- Result: suite green; the daily-limit test fails with the check removed
- Evidence: `luajit tests/run.lua` -> `668 passed, 0 failed`; with the `daily` line removed -> `667 passed, 1 failed` (FAIL test_heart_medallion :: 2 bought per day...)
- Next: deploy and in-game check

## 2026-12-15 07:59 | VERIFY | Deployed for the in-game check
- Did: `python tools/pipeline/deploy.py guildgames`
- Result: `GuildGames-Dev: 120 files, 5 written, 0 removed`; /reload is enough
- Evidence: deploy output
- Next: user runs the in-game checklist in verify.md (icon, Left today, 3rd buy refused, Use +1 on the shown companion); then start 129

## 2026-12-15 09:20 | NOTE | Items.Give returns the given count now (129)
- Did: `Items.Give(id, why, count)` returns how many were given instead of the new total; callers checked (DungeonDev reads the count itself)
- Result: 128 tests still green
- Evidence: `luajit tests/run.lua` -> `681 passed, 0 failed`
- Next: in-game checklist in verify.md (restart the game: 130 added a file)

## 2026-12-15 10:50 | DEVIATION | Used from the Abilities view's Items tab too
- Did: user: put the medallion in the Abilities view's "Heilung" (Healing) tab, rename it to Items, show every item used on one companion there. Core/Minigames/Items.lua: `Items.CompanionItems`, `Items.CompanionRefusal`, `Items.UseOnCompanion` for care/heart/healing items (care and hearts by the companion's uid); UI/AbilitiesView.lua: tab `items` (bag icon), the items as 40 px icon tiles (6 per row) with count and refusal mark, tooltip name/effect/why not, `UseItem` (result line, sparks, CAUGHT_CHANGED, publish after a heart); deDE (4 keys new, 3 unused removed); README; CHANGELOG; tests: test_load Items tab block (medallion, toy, draught, salts), layout states with 0/6/12 tiles, test_healing_items companion items test. The Care Elixir is not on the tab (it acts on every companion)
- Result: green; deployed
- Evidence: `luajit tests/run.lua` -> `686 passed, 0 failed`
- Next: /reload; AZEcaught > Abilities > Items: 6 icons, hover tooltips, click the medallion -> "+1" in the hearts and the history

## 2026-12-15 10:15 | NOTE | Released in GuildGames 1.13.0
- Did: release commit c8107ab, tag guildgames/v1.13.0 pushed, dist zip built (reproducible), CurseForge file 10322455
- Result: user confirmed the in-game look and use of the Items tab before the release; the remaining in-game rows stay open
- Evidence: `luajit tests/run.lua` -> `686 passed, 0 failed`
- Next: in-game checks of verify.md on the live build, then status done
