# 174 Survivor compact level-up cards: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-17 22:41 | PLAN | Feature created
- Did: scaffolded `features/174-survivor-compact-level-up-cards/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-17 22:55 | PLAN | spec filled, baseline taken
- Did: filled spec.md (R1-R5, T1-T5, RF1-RF5); user decisions: rarity icon = group icon, fewer than 5 open -> fewer cards
- Result: plan ready, no code changed yet
- Evidence: `luajit tests/run.lua` -> 770 passed, 0 failed; balance bots before: evidence/bots-before.txt (weapon-first median 1:19, return 0.947)
- Next: T1 in Core/Minigames/Survivor.lua (OFFER_SIZE = 5, GROUP_ICONS); then re-run `luajit tools/survivor_balance.lua` and check tests/test_survivor_balance.lua BASELINE_BEST_RETURN (+0.05) still holds, since 5 choices make runs stronger

## 2026-12-18 06:16 | BUILD | T1-T3 offer of 5, group icons, compact cards with tooltip
- Did: `Core/Minigames/Survivor.lua` OFFER_SIZE = 5 and GROUP_ICONS (INV_Sword_04, Ability_Warrior_BattleShout, Spell_Holy_WordFortitude; all three already used elsewhere in the addon, added to ICONS for the probe). `UI/SurvivorArena.lua` pure `CardLayout(count)` and `CardTooltip(run, choice)`, 5 cards built, face = icon + one-line name + group icon; level, slots and description moved to the tooltip; tooltip refreshes when an offer changes under the mouse. Tests: test_survivor offer 1..OFFER_SIZE; test_games_ui card test rewritten (group icon, tooltip lines, heal card), new layout test for 1..5 cards and the face.
- Result: offline green except the balance test (below).
- Evidence: `luajit tests/run.lua` -> 770 passed, 1 failed (tests/test_survivor_balance.lua:18: best return per stake 1.114)
- Next: T4 balance decision from the user.

## 2026-12-18 06:16 | DEVIATION | card 54x66, group icon under the name with a colour frame
- Did: cards 54 px wide with 3 px gaps (5 cards = 282 px, 4 px to the arena edge) instead of 52/4 to give names 2 px more; the group icon sits under the name (a corner icon would overlap the 30 px ability icon) with a 1 px frame in the group colour instead of a tint (ui-rules: category = icon + border colour). spec.md updated.
- Result: names still truncate often ("Chain lightning", "Throwing knives", "Regeneration"); full name is the tooltip title.
- Evidence: test_games_ui "survivor level-up cards: 1..5 cards and their faces never overlap" passes.
- Next: in-game look check.

## 2026-12-18 06:16 | TEST | T4 balance bots after the offer of 5
- Did: `luajit tools/survivor_balance.lua` (200 runs per bot), saved to evidence/bots-after.txt.
- Result: weapon-first return per stake 0.947 -> 1.061 (mean 2:41 -> 4:36, median 1:19 -> 1:30); first 0.441 -> 0.469, last 0.549 -> 0.469, second 0.415 -> 0.431, passive-first 0.037 -> 0.021. On the 40 test seeds weapon-first is 1.114, above the limit 0.9523 + 0.05, so tests/test_survivor_balance.lua fails. A best play above 1.0 means players win more AzeCoin than they stake on average.
- Evidence: evidence/bots-before.txt, evidence/bots-after.txt
- Next: BLOCKED on the user: rebalance (e.g. flatter payout or stronger enemies) or accept and move BASELINE_BEST_RETURN.

## 2026-12-18 06:40 | DECISION | balance: accept the profit for now
- Did: measured fixes with the bots: PAYOUT_STEP 4 or 3 barely helps (weapon-first 1.051 / 1.028); payout from 1:05 gives 0.959, from 1:10 0.863. 1:05 turned out to shift the whole minute grid (milestones, cap, hint string, payout tests), so the user was asked again and chose "accept profit for now". BASELINE_BEST_RETURN raised to 1.114 (the 40-seed value) in tests/test_survivor_balance.lua.
- Result: suite green; the best play returns about 6% over its stake on average.
- Evidence: `luajit tests/run.lua` -> 771 passed, 0 failed
- Next: docs and deploy.

## 2026-12-18 06:42 | DOC | T5 docs and deploy
- Did: README Survivor level-up text, CHANGELOG Unreleased line, doc.md, verify.md matrix and in-game checklist (GuildGames has no docs/status.md). Deployed.
- Result: deployed to the dev copy; /reload is enough (no TOC change).
- Evidence: `python tools/pipeline/deploy.py guildgames` -> GuildGames-Dev: 121 files, 3 written, 0 removed
- Next: BLOCKED on the user: in-game checklist in verify.md (card row, face, tooltip, queued level-ups, optional /ggd anim and German names); then set rows IN-GAME and status done.

## 2026-12-18 07:00 | VERIFY | in-game look confirmed by the user
- Did: user reloaded and tested the level-up cards in game.
- Result: R2, R3, R5 set IN-GAME (card row, face, tooltip, group icons shown). Still open: RF1 German names, RF3 queued level-ups (not reported explicitly), optional /ggd anim.
- Evidence: user report 2026-12-18 "tested reloaded looks good"
- Next: user accepts RF1/RF3 or checks them; then status done (INDEX + spec) and commit when asked.

## 2026-12-18 07:10 | DEVIATION | card names shrink before they are cut
- Did: user: "text below icons is quickly trimmed, can we scale it smaller". `UI/SurvivorArena.lua` showCards sets the name with the existing `Widgets.FitText` (min scale 0.7, about 7 px from GameFontNormalSmall's 10), so long names shrink first and only then end in "...". spec R2 unchanged in intent (one line, truncated as a last resort).
- Result: offline green; deployed.
- Evidence: `luajit tests/run.lua` -> 771 passed, 0 failed; deploy -> GuildGames-Dev: 121 files, 1 written, 0 removed
- Next: user /reload and look at long names (Chain lightning, Throwing knives); then RF1/RF3 acceptance and done.

## 2026-12-18 07:20 | VERIFY | shrinking names confirmed by the user
- Did: user reloaded and checked the shrunk card names.
- Result: RF1 IN-GAME for the English client. Open: German client names, RF3 queued level-ups (not reported explicitly).
- Evidence: user report 2026-12-18 "looks good"
- Next: user accepts RF3 / German check or tests them; then status done (INDEX + spec) and commit when asked.

## 2026-12-18 06:45 | DONE | released in 1.14.0
- Did: user asked "commit push release" after being asked about the open rows; RF1 (German) and RF3 (queued level-ups) recorded as accepted in verify.md. Status done; released with GuildGames 1.14.0 (the 11 new challenges stay unscheduled, user decision).
- Result: done.
- Evidence: release commit and tag guildgames/v1.14.0 (hash in INDEX.md).
- Next: none; balance (best play 1.061) to revisit in a later feature.
