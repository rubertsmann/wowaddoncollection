# 108 Companion wounds between duels: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 10:31 | PLAN | Feature created
- Did: scaffolded `features/108-companion-wounds-between-duels/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 10:38 | PLAN | spec written
- Did: spec.md filled (requirements, design, tasks, review focus, checklist); proposed decisions marked "proposed"
- Result: plan only, nothing built (user asked for planning)
- Evidence: spec.md
- Next: user confirms or changes the proposed decisions (108: D1-D3, 109: D4); then build 108 first, 109 after

## 2026-12-11 10:46 | DECISION | user answers to the 10 questions
- Did: user answered: ring around the pet circle; recovery only with all needs ok; 25%/h; NPC duels only; reuse Healing Draught and Smelling Salts outside duels at their prices; Books/Healing toggle in the Abilities view; tooltip bar + line; fainted greyed + badge, no pose; innkeeper free. Visuals added to 108 (pet view ring, Companion view bar, Abilities bar + portrait hover, collection rows, team pick, tooltip); items split into 112
- Result: plans updated, nothing built
- Evidence: spec.md Decisions
- Next: build order 108, then 109, then 112, with the user's in-game check after each

## 2026-12-11 11:20 | BUILD | T1-T11 built
- Did: `Core/Minigames/Wounds.lua` (new, in both TOCs and tests/run.lua); AzeCaught settles on tick, rest and wake and keeps `hpPct`/`hpAt` on load; `Duel.New` start health; `DuelSession` passes `startHealth`; `DuelPick` refuses fainted and stores the shares; `Duels.Start` sets `session.npc` before the first prompt; NPC duel end stores the shares; `NpcDuels.Refusal`/`CanChallenge` "fainted"; `Model.HealthView`, `Model.HealthBarMarkup`, `Model.BarPiece` (the panel's stat bars use it too); `Widgets.CreateHealthBar`; pet view ring (new texture `UI/Textures/RingArcsThin.tga` from `tools/ring_arcs_thin.py`, orbit 4 px wider); Companion view Health bar (model 130 px tall, `Panel.CompanionRows`); Abilities bar + portrait tooltip; collection and team pick rows; tooltip; `/ggd wounds`; deDE; README, CHANGELOG, doc.md
- Result: built; resting companions recover by their frozen needs (open question taken as proposed, D10)
- Evidence: `luajit tests/run.lua` -> 568 passed, 0 failed; deploy: "GuildGames-Dev: 107 files, 18 written, 0 removed"
- Next: user restarts the game and runs the in-game checklist in verify.md

## 2026-12-11 11:20 | DEVIATION | share precision, session.npc order
- Did: `hpPct` is a number at full precision, not an integer (rounding on every 5 s tick lost about 14% of the recovery); `hpAt` added. `session.npc` was set after `Duels.Start`, so the first pick prompt did not know it was an NPC duel; it is now set inside `Start` (test_load found it)
- Result: spec.md updated (Design, Decisions D10, D11)
- Evidence: test_wounds "the needs tick settles the recovery", test_load "wounds show in every view"
- Next: in-game checklist

## 2026-12-11 11:25 | DECISION | health is always green
- Did: user: the bar turning yellow by its share is not good, it should always stay green. `Model.HealthView` colours every wounded share green, only fainted grey; the 25% / 60% marks stay; test_wounds and doc.md updated
- Result: done
- Evidence: `luajit tests/run.lua` -> 568 passed, 0 failed; deploy "GuildGames-Dev: 107 files, 3 written, 0 removed"
- Next: user `/reload`s and continues the in-game checklist in verify.md

## 2026-12-11 11:27 | VERIFY | always-green bar confirmed in game
- Did: user checked the health bar after the colour change: "green works as expected"
- Result: the colour of R7-R11 confirmed in game; the rest of the in-game checklist not reported, those rows stay NOT-VERIFIED
- Evidence: user report in chat
- Next: user runs the remaining verify.md checklist items when convenient; build 109 meanwhile (user asked to move on)

## 2026-12-11 11:44 | DONE | user accepted the remaining rows
- Did: recorded the user's acceptance in verify.md "Accepted gaps"; status done in spec.md and INDEX.md
- Result: done; not committed yet (commit hash goes into INDEX.md when the user asks for the commit)
- Evidence: user message 2026-12-11
- Next: commit when the user asks
