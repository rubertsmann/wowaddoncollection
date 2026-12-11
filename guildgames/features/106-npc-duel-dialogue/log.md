# 106 NPC duel dialogue: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 09:50 | PLAN | Feature created
- Did: scaffolded `features/106-npc-duel-dialogue/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 09:52 | PLAN | Spec written
- Did: spec.md R1-R9, T1-T7, RF1-RF5, decisions (English only, data file by npc id, skill, generic dialogue per tier for every NPC, seed per meeting, multi-line page box)
- Result: plan ready; user said to build it (new feature request with the details), no open blocking question
- Evidence: spec.md
- Next: T1 data file

## 2026-12-11 10:00 | BUILD | T1-T6 data, module, window, after-duel line, dev command, skill
- Did: new `Core/Data/NpcDialogueData.lua`, `Core/Minigames/NpcDialogue.lua`, `UI/NpcDialogueView.lua`, `tests/test_npc_dialogue.lua`,
  `.claude/skills/guildgames-new-npc-dialogue/SKILL.md`; changed `UI/DuelInvite.lua` (NPC click opens the window), `UI/NpcDuelButton.lua`
  (SayAfter), `UI/DuelDev.lua` (/ggd npcdialog), `UI/Window.lua` (icon kind nextpage), both TOCs, `tests/run.lua`, `Locales/deDE.lua`,
  `tests/test_load.lua` (layout check, window flow test, boss test clicks through the dialogue)
- Result: baseline 551/0; after 557 passed, 0 failed
- Evidence: `luajit tests/run.lua` -> 557 passed, 0 failed
- Next: docs and deploy

## 2026-12-11 10:02 | DOC | README, CHANGELOG, doc.md, verify.md
- Did: README bullet "NPC duel dialogue", CHANGELOG 1.6.0 "New: NPC duel dialogue", doc.md, verify.md with the in-game checklist; status verifying
- Result: docs match the code
- Evidence: files
- Next: deploy to the dev copy; the user runs the verify.md in-game checklist after /reload; nothing committed (not asked)

## 2026-12-11 10:07 | VERIFY | in-game checklist
- Did: user ran the verify.md in-game checklist (105 and 106 together)
- Result: user reports "works as expected"; checklist ticked, R1, RF5 now IN-GAME
- Evidence: user report in chat, 2026-12-11
- Next: commit when the user asks, then status done with the hash in INDEX.md

## 2026-12-11 11:44 | DONE | user accepted the remaining rows
- Did: recorded the user's acceptance in verify.md "Accepted gaps"; status done in spec.md and INDEX.md
- Result: done; not committed yet (commit hash goes into INDEX.md when the user asks for the commit)
- Evidence: user message 2026-12-11
- Next: commit when the user asks
