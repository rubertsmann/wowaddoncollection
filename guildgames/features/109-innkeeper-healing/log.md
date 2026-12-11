# 109 Innkeeper healing: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 10:31 | PLAN | Feature created
- Did: scaffolded `features/109-innkeeper-healing/` from the templates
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

## 2026-12-11 10:49 | DECISION | healing parade in the 3D view
- Did: user: show each healed companion in the 3D view, death pose -> idle/celebrate, max 1 s each; added R4b, T5b, RF6, RF7; proposed cap of 6 (most wounded first)
- Result: plan updated, nothing built
- Evidence: spec.md
- Next: build 108, then 109, then 112

## 2026-12-11 11:41 | BUILD | T1-T7 built
- Did: `Api.GossipOptions` (Core/Game/Api.lua); new `Core/Minigames/Innkeeper.lua` (detection, conversation, parade order, seed); `INNKEEPER` section in `Core/Data/NpcDialogueData.lua` and its check in `NpcDialogue.Check`; `UI/NpcDialogueView.lua` takes generic conversations (`OpenConversation`), the duel dialogue goes through it, plus `Parade`/`ParadeStep`; new `UI/InnkeeperTab.lua` (tab, tooltip, Heal); `ModelView.ANIMATION.cheer`; `ICON_BUTTON.rest`; `/ggd innheal [wound]`; 7 deDE strings; both TOCs and tests/run.lua; README, CHANGELOG, doc.md, the skill guildgames-new-npc-dialogue (section 4b)
- Result: built; decisions D6-D8 in spec.md
- Evidence: `luajit tests/run.lua` -> 573 passed, 0 failed; deploy "GuildGames-Dev: 109 files, 11 written, 0 removed"
- Next: user restarts the game (new files) and runs the in-game checklist in verify.md; then 112

## 2026-12-11 11:42 | VERIFY | in-game check passed
- Did: user ran the in-game check: "Innkeeper healing works as expected"
- Result: R2 and R4b IN-GAME; RF1, RF2, RF4 and RF6 stay READ-ONLY (need the user's acceptance for done)
- Evidence: user report in chat
- Next: user accepts the READ-ONLY rows (then status done, after a commit); then 112

## 2026-12-11 11:44 | NOTE | READ-ONLY rows stay open
- Did: user chose to keep RF1, RF2, RF4, RF6 open
- Result: status stays verifying
- Evidence: user message 2026-12-11
- Next: user checks those rows when one of the cases comes up in game
