# 138 Survivor passive build abilities: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:06 | PLAN | Feature created
- Did: scaffolded `features/138-survivor-passive-build-abilities/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:20 | PLAN | Spec written: ten passive-build abilities
- Did: read `Core/Minigames/Survivor.lua` (items, offer, DefenseStats, moveEnemies), `UI/SurvivorArena.lua` (item text, passive HUD row), `tests/test_survivor.lua` (standoff and frenzy bot tests); filled spec.md (10 abilities, R1-R8, T1-T9, RF1-RF5)
- Result: plan ready; three open questions (Q1 requires gating, Q2 passive cap 10, Q3 undying in staked runs), defaults written in spec.md
- Evidence: spec.md; HUD row fits ~14 passive icons (290 px arena, 17 px per slot) -> 22 passives need a cap
- Next: wait for the user's answers to Q1-Q3 (or no objection), record them under Decisions, then T1 (balance baseline bots)

## 2026-12-16 11:20 | DECISION | Gating extended, caps 5 weapons + 5 passives
- Did: recorded the user's answers in spec.md: gating yes and checked every existing item (only `reach` gets a gate; revenge, last stand, undying gain root passives); caps 5 weapons (was 6) + 5 passives; R4, T1, T2, non-goals, checklist updated
- Result: Q1 and Q2 decided; Q3 (undying during a bet) asked again in plain words
- Evidence: spec.md "Decisions"
- Next: wait for Q3, then T1 (balance baseline under old rules and under 5 + 5 caps)

## 2026-12-16 11:40 | DECISION | Three groups of five, one gating rule, bet targets moved to 161
- Did: rewrote spec.md: groups attack / upgrade / passive effect (5 each), gating only on upgrades by what they upgrade (table for all 25 + 10 items), 10 abilities split into 6 upgrades + 4 passive effects, heal fallback (the vitality fallback would break the cap), balance R7 on 145's difficulty and 161's payout curve
- Result: plan only (user: "only plan"); no open questions; the payout change ("every run endless, linear to 10:00") is its own feature 161
- Evidence: spec.md Decisions; validation rule `Core/Data/Games.lua:227` (loss must be the full stake) read for 161
- Next: wait for the user's go; build order 145 -> 161 -> 138, then T1 (bots and baseline)

## 2026-12-17 21:30 | BUILD | T1-T9 groups, gating, ten abilities, balance, UI
- Did: T1 bots `tests/survivor_bots.lua` + `tools/survivor_balance.lua`, baseline evidence/baseline.txt (on 161's curve); T2 `Survivor.ITEMS` kind active/upgrade/passive + requires, `MAXIMUM` 5/5/5, `Unlocked`, `GroupCounts`, heal fallback; T3-T6 venom, bramble, siphon, bulwark, retribution, overgrowth, revenge, laststand, frostaura, undying in `DefenseStats`, `heal()`, `moveEnemies`, `step`; T7 balance (revenge push removed, 1 s cooldown) evidence/after.txt; T8 `UI/SurvivorArena.lua` three rows, card corner + slots, effects, deDE strings; T9 README, CHANGELOG, doc.md
- Result: built with 161 as one block; R7 parity clause not met (spec Q1)
- Evidence: `luajit tests/run.lua` -> 769 passed, 0 failed; 200-seed bots: weapon-first median 1:19, return 0.947 (baseline 0.999), longest 18:37; passive-first median 0:32
- Next: deploy, then the user runs the verify.md in-game checklist and answers Q1

## 2026-12-17 21:30 | DEVIATION | Revenge without push; parity clause open
- Did: removed revenge's 15 px push after a weapon-first bot (seed 3: cleave + nova + revenge) ran to the 30:00 limit; without the push the same run ends at 14:14; revenge fires at most once a second
- Result: every bot run ends; spec.md Decisions and Q1 updated
- Evidence: scratch runs logged in spec.md; evidence/after.txt
- Next: user decides Q1 (accept / stronger early defence / base thorns)

## 2026-12-17 21:32 | BLOCKED | Deployed, in-game check needs the user
- Did: `python tools/pipeline/deploy.py guildgames`
- Result: dev copy updated, no TOC change (/reload is enough)
- Evidence: "GuildGames-Dev: 121 files, 4 written, 0 removed"
- Next: user runs the verify.md in-game checklist
