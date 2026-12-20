# 182 Survivor life paths and elemental afflictions: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-19 23:10 | PLAN | Feature created
- Did: scaffolded `features/182-survivor-life-paths-and-elemental-afflictions/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-19 23:15 | PLAN | Spec for life paths, bramble and elemental afflictions
- Did: spec.md (20 requirements in 3 parts, 14 tasks, 6 review focus items, checklist, decisions, 3 open questions) from the store design; verify.md rows for every R and RF plus the in-game checklist; read UI/SurvivorArena.lua card code (arena 290x200, cards 54x66, 5 per row) to plan the two-row target grid; checked that run fields are only used by Survivor, its arena and tests/tools
- Result: plan ready, no code changed
- Evidence: baseline `luajit tests/run.lua` -> "777 passed, 0 failed" (2026-12-19 22:58)
- Next: user answers Q1-Q3 (or says go with the defaults); then T1 (MaxHealth + vitality scaling)

## 2026-12-19 23:40 | DECISION | Go with the defaults
- Did: the user said "implement it"; Q1-Q3 taken at their defaults (spec Decisions)
- Result: build started; features 183 (empty start) and 185 (bramble ring times reach) had changed Survivor.lua since the plan, built on top
- Evidence: sim before: full mean 13:21, half 13:57, weak 0:13 (`luajit tools/survivor_sim.lua 8`)
- Next: T1-T9 in Core

## 2026-12-20 00:05 | DEVIATION | Menu inside run.choices; frost and shadow numbers
- Did: element menu as cards in run.choices (pick "element" / "target"), Back as Survivor.ElementBack; enemy.chill (CHILL_FACTOR 0.7, never with the nova slow) instead of the nova slow for frost; enemy.root its own timer (no slowFactor refactor); shadow on attacks heals 0.5% max health per kill; strikeBack split into a deflect hit and a thorns hit (each carries its own element); spec R10, R15, R18 updated
- Result: first version held runs open: 3 of 600 frenzy-test runs reached 30:00 (frost on fast attacks + frost aura + root), shadow 3% of attack damage kept the full build alive past 30:00; after the change the 600 runs end (longest 8:37)
- Evidence: scratch diagnostics per element on the full build: none 14:22, fire 14:13, frost 14:33, storm 15:26, shadow 15:54, earth 15:53, arcane 16:09 (all owned targets one element)
- Next: tests, UI

## 2026-12-20 00:12 | BUILD | T1-T13 done
- Did: Core/Minigames/Survivor.lua (MaxHealth, refreshHealth, excludes, heartwood/colossus/phoenix/eternal, undyingReady, overgrowth cap, bramble root, ELEMENTS/ELEMENT_EFFECTS, applyHit/burn/chill/arc/quake/push, element menu); UI/SurvivorArena.lua (texts, ElementLayout, tiles, Back, HUD rings + tooltips, effects, enemy tints); UI/Window.lua (back icon kind); Locales/deDE.lua; tests/test_survivor_elements.lua (new, 13 tests), test_games_ui (2 tests), test_survivor / test_survivor_abilities (bramble 10 px, 15 upgrades), test_survivor_cap + tools/survivor_sim.lua use MaxHealth; skills page: Life upgrades family, SUMMARY lines, split-path forks from game items, store emptied of what shipped, elements system "shipped"
- Result: all green
- Evidence: `luajit tests/run.lua` -> "796 passed, 0 failed"; `node tools/survivor_skills_page_check.js` -> "survivor-skills.html OK: 39 abilities, 6 ideas, 0 changes, 15 effects, 1 systems, 11700 preview frames"; artifact updated to 1797722169-f346
- Next: balance table, deploy

## 2026-12-20 00:14 | TEST | Balance before / after (R19)
- Did: `luajit tools/survivor_sim.lua 8` before any change and after
- Result: full 13:21 -> 15:13 (+14%), half 13:57 -> 15:22 (+10%, limit +20%), weak 0:13 -> 0:13 (under 2:00; it dies at 0:10 when the random first pick is not an attack, since feature 183); cap test (full 11-16 min) and balance test (best return +5 points at most) pass
- Evidence: after: "full build, 8 runs: mean 15:13, median 15:10", "half build, 8 runs: mean 15:22, median 15:12", "weak build, 8 runs: mean 0:13, median 0:10"
- Next: deploy, in-game checklist

## 2026-12-20 00:16 | VERIFY | Deployed; in-game checks open
- Did: `python tools/pipeline/deploy.py guildgames`; README, CHANGELOG, doc.md, verify.md (every R/RF OFFLINE), INDEX -> verifying
- Result: "GuildGames-Dev: 123 files" (no TOC change: /reload is enough)
- Evidence: deploy output above
- Next: user runs the in-game checklist in verify.md (menus, German, icons, effects); then T14 is ticked and the feature can be marked done; commit only when asked

## 2026-12-20 00:42 | DEVIATION | Frail early monsters (user request)
- Did: Survivor.HealthFactor(run) in Core/Minigames/Survivor.lua caps the spawn health factor by tower level (EARLY_HEALTH, EARLY_RAMP 3.3); spawn uses it. Test "survivor early monsters" in tests/test_survivor.lua; README, CHANGELOG
- Result: before, a fresh tower with one level-1 weapon died at about 12 s (183 removed the free bolt); the best bot's median was 19 s, which hid the late-game strength from the balance test. Ramp 1.6 gave return 1.323 (guard 1.164); ramp 3.3 gives 1.092 (committed version: 1.114)
- Evidence: `luajit tests/run.lua` -> "797 passed, 0 failed"; sim "full build, 8 runs: mean 15:14", "half build, 8 runs: mean 15:18"; weapon-first 40 seeds median 119 s (committed: 79 s)
- Next: user plays the first minute in game (one-hit kills through level 5); then the in-game checklist in verify.md

## 2026-12-20 01:50 | VERIFY | In-game play session (user)
- Did: user played Survivor in game with the deployed build (182 life paths and elements, 183 opening pick, 185 upgrade reach, frail early monsters)
- Result: user: "in general it works fine", a run lasted over 5 minutes; balance not judged yet ("still not sure about the balancing"). Single verify.md rows were not reported one by one
- Evidence: user report in chat, no screenshot
- Next: user decides whether the general pass closes the open verify.md rows (then status done) or names the balance points to tune
