# 103 Duel level and rarity scaling: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-10 23:44 | PLAN | Feature created
- Did: scaffolded `features/103-duel-level-and-rarity-scaling/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-10 23:44 | PLAN | Spec filled
- Did: wrote spec.md: rarity multiplier 1.0/1.1/1.1/1.2/1.3 (R1), one `Arena.DuelLevel` from atk/def (R2), shown in every fight context (R3-R5), TLevel and arena level kept for care/ranking and arena progress (R6). Listed every level display found by grep (DuelView, DuelModel, NpcDuelButton, NpcDuels kept team, AzeCaughtPanel, AbilitiesView, TeamDialog, Model, DuelDev).
- Result: plan ready, no code changed
- Evidence: prod SavedVariables numbers for Jaina (atk 686 / def 505 / vit 520, TLevel 141, arena level 1) quoted in spec Background
- Next: user answers the 3 open questions (mixed versions, single-hit cap, elite vs rare), then T1

## 2026-12-10 23:58 | DECISION | Open questions answered
- Did: recorded the user's answers in spec.md Decisions: rarity 1.0/1.05/1.1/1.2/1.3; refuse older versions (already done by the exact-version gate, R9, tests only); no single-hit cap, balance tests instead (R10, T9); "Lv {n}" text; 1.5.0 challenges run out; TLevel unchanged; no strength warning; NPC duel reward unchanged
- Result: spec complete, no open questions
- Evidence: n/a (plan only)
- Next: T1 (rarity values) and T2 (Arena.DuelLevel + tests) once the user gives the go

## 2026-12-11 00:26 | BUILD | T1-T11 built
- Did: `COMBAT_RARITY` 1/1.05/1.1/1.2/1.3 (`Core/Minigames/AzeCaught.lua`); `Arena.DuelLevel` (`Core/Minigames/Arena.lua`); plate row level/arenaLevel/tlevel (`Core/View/DuelModel.lua`) and its tooltip (`UI/DuelView.lua`); NPC duel button range and per-creature "Lv" (`UI/NpcDuelButton.lua`); kept fighter `dl` (`Core/Minigames/NpcDuels.lua`) shown in `UI/AzeCaughtPanel.lua`; roster `duelLevel` and catch view `duelLevel` (`Core/View/Model.lua`, `UI/AzeCaughtPanel.lua`); `TeamDialog.AddLevelLines` and duel level on roster rows, slots, cards (`UI/TeamDialog.lua`); `UI/AbilitiesView.lua`; `/ggd` DL (`UI/DuelDev.lua`); deDE strings, unused "Lv" removed; tests `tests/test_duel_level.lua` (new), `test_duel_view_model`, `test_npc_duels`, `test_duel_remote` (1.6.0 vs 1.5.0); README, CHANGELOG, `docs/protocol.md`, doc.md, verify.md
- Result: offline green. Balance: world boss vs normal at level 60, even spread: 3 hits (was 1), back 6; worst spread still 2+. Known gap: type weights stack with rarity (demon world boss can one-shot a worst-spread beast), logged in spec Decisions
- Evidence: `luajit tests/run.lua` -> 535 passed, 0 failed (baseline 530 passed, 0 failed)
- Next: user's in-game QA run (verify.md checklist), then the user decides on commit; 104 starts after that

## 2026-12-11 00:38 | DEVIATION | Duel level in every companion hover
- Did: user asked for the duel level in the Abilities tab hovers and the other hovers. The level lines moved to one helper `UIHelpers.AddLevelLines` (`UI/Helpers.lua`), used by `AzeCaughtPanel.ShowCompanionTooltip` (roster rows, slots, collection rows, rename button), the team picker cards, the arena replay name hover, and new name/level hovers in the Abilities tab (`UI/AbilitiesView.lua`). The Companion view's fighter tooltip (`UI/ArenaView.lua`) lists the duel level; the companion model's info panel shows my companion's own duel level lines instead of the wild creature's
- Result: offline green; spec Decisions and doc.md updated
- Evidence: `luajit tests/run.lua` -> 535 passed, 0 failed
- Next: user's in-game QA run (verify.md checklist, plus the Abilities tab name/level hover), then commit on the user's word; 104 after that

## 2026-12-11 00:48 | DEVIATION | Label renamed to DLvl
- Did: user asked to call every instance DLvl. Duel contexts now use "DLvl {n}" (plate, NPC duel button and its team range, team picker rows/slots/cards, Abilities tab, roster row, kept teams, hover lines, info panel, Companion view tooltip) and "DLvl (duel level): strength in a fight, ..." as the explanation; `/ggd` prints `DLvl<n>`. deDE uses DLvl too. Removed unused "Duel level {level}" and "Lv {level}"; Survivor Dash keeps "Lv {n}" (run level). README, CHANGELOG, protocol.md, spec R7, doc.md, verify.md updated
- Result: offline green
- Evidence: `luajit tests/run.lua` -> 535 passed, 0 failed
- Next: deploy, user's in-game QA run, then commit on the user's word; 104 after that

## 2026-12-11 00:50 | DONE | In-game QA passed
- Did: user checked the build in game ("looks good"); verify.md in-game rows and checklist ticked, R6/R8 READ-ONLY accepted; status done in spec, doc and INDEX
- Result: feature done, ships with the next release (1.6.0)
- Evidence: `luajit tests/run.lua` -> 535 passed, 0 failed; user QA 2026-12-11
- Next: commit and push; then 104 from T1 on the user's go
