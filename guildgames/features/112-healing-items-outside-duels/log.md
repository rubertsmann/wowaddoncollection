# 112 Healing items outside duels: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 10:44 | PLAN | Feature created
- Did: scaffolded `features/112-healing-items-outside-duels/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 10:46 | DECISION | user answers to the 10 questions
- Did: user answered: ring around the pet circle; recovery only with all needs ok; 25%/h; NPC duels only; reuse Healing Draught and Smelling Salts outside duels at their prices; Books/Healing toggle in the Abilities view; tooltip bar + line; fainted greyed + badge, no pose; innkeeper free. Visuals added to 108 (pet view ring, Companion view bar, Abilities bar + portrait hover, collection rows, team pick, tooltip); items split into 112
- Result: plans updated, nothing built
- Evidence: spec.md Decisions
- Next: build order 108, then 109, then 112, with the user's in-game check after each

## 2026-12-11 11:50 | BUILD | T1-T4 healing items outside duels
- Did: Core/Minigames/Items.lua (wound field, WoundRefusal, WoundItems, UseOnCompanion, battle effect outside a duel, journal); UI/AbilitiesView.lua (Books/Healing tabs, Healing rows, UseHealing with sound, sparks and result line); Locales/deDE.lua (12 keys, both effect texts); tests/test_healing_items.lua (4 tests); tests/test_load.lua (layout states for both tabs, the Healing tab use); README, CHANGELOG, skill guildgames-new-item
- Result: built and deployed; status verifying
- Evidence: `luajit tests/run.lua` -> 577 passed, 0 failed; deploy "GuildGames-Dev: 109 files, 3 written, 0 removed"
- Next: user runs the verify.md in-game checklist (R5, R6, RF3)

## 2026-12-11 12:01 | VERIFY | in-game check passed
- Did: user ran the verify.md in-game checklist
- Result: "tested worked correctly"; R5, R6, RF3 IN-GAME; status done
- Evidence: user report in chat, 2026-12-11
- Next: commit (user asked); hash into INDEX.md
