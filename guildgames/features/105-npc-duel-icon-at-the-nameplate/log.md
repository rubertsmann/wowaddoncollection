# 105 NPC duel icon at the nameplate: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 09:31 | PLAN | Feature created
- Did: scaffolded `features/105-npc-duel-icon-at-the-nameplate/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 09:33 | PLAN | spec filled
- Did: spec.md R1-R8, design (NpcDuels.CanChallenge, Api.NpcInfo/TargetNpcFacts, NPC path in UI/DuelInvite.lua, dialog button removed), T1-T5, RF1-RF5; user chose non-attackable NPCs only
- Result: plan ready, no code changed
- Evidence: baseline `luajit tests/run.lua` -> 549 passed, 1 failed (test_load boss duel UI run, 104 work in progress)

## 2026-12-11 09:33 | BLOCKED | another session edits the same files
- Did: nothing in code: UI/NpcDuelButton.lua, Core/Minigames/NpcDuels.lua, tests/test_load.lua changed at 09:30-09:33 by the 104 session ("Fights last in its own team")
- Result: waiting so the two sessions do not overwrite each other
- Evidence: file times 09:30:40 / 09:32:06 / 09:32:56, test text changed between two runs
- Next: when the user says 104's edits are done (suite green), start T1

## 2026-12-11 09:36 | DECISION | toggle like the rope icon; unblocked
- Did: R9 + T6 added (options button "NPC duel icon: on/off", /gg caught duelicon, db.ui.duels.npcIcon default on)
- Result: the 104 session stopped editing; suite green
- Evidence: `luajit tests/run.lua` -> 550 passed, 0 failed (09:35)
- Next: T1

## 2026-12-11 09:41 | BUILD | T1-T6 nameplate icon for NPCs, toggle, dialog button removed
- Did: NpcDuels.CanChallenge (Core/Minigames/NpcDuels.lua); Api.NpcInfo(unit) replaces DialogNpc, Api.TargetNpcFacts (Core/Game/Api.lua); NPC path in UI/DuelInvite.lua (badges companion, team); UI/NpcDuelButton.lua keeps tooltip/refusals/duel end, adds Facts/Target/Forget/FillTooltip/Start, dialog frame code removed; Duels.Settings().npcIcon, options button and /gg caught duelicon (UI/AzeCaughtOptions.lua, Core/Game/Catcher.lua); deDE lines; /ggd npcduel uses NpcInfo
- Result: tests rewritten from the dialog button to the target icon (test_load NPC tooltip + setting, boss duel UI run; test_npc_duels rule table)
- Evidence: `luajit tests/run.lua` -> 551 passed, 0 failed
- Next: docs

## 2026-12-11 09:41 | DOC | README, CHANGELOG, doc.md, verify.md; deployed
- Did: README NPC duels bullet, CHANGELOG Unreleased line (and 104's "a dialog teaches" line now "meeting an NPC"); doc.md; verify.md R1-R9, RF1-RF5; 104's R9 ("dialog Duel button tooltip") now shows at the nameplate icon
- Result: all rows OFFLINE except R7, RF2 (READ-ONLY) and the in-game look
- Evidence: `python tools/pipeline/deploy.py guildgames` (dev copy)
- Next: user runs verify.md in-game checklist after /reload; nothing committed (not asked)

## 2026-12-11 10:07 | VERIFY | in-game checklist
- Did: user ran the verify.md in-game checklist (105 and 106 together)
- Result: user reports "works as expected"; checklist ticked, R7, RF2, R2 now IN-GAME
- Evidence: user report in chat, 2026-12-11
- Next: commit when the user asks, then status done with the hash in INDEX.md

## 2026-12-11 11:44 | DONE | all rows verified
- Did: status done in spec.md and INDEX.md (no open rows since the in-game check)
- Result: done; not committed yet
- Evidence: verify.md, user report 2026-12-11
- Next: commit when the user asks
