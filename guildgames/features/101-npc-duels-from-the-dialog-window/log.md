# 101 NPC duels from the dialog window: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-10 16:16 | PLAN | Feature created
- Did: scaffolded `features/101-npc-duels-from-the-dialog-window/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-10 16:19 | PLAN | spec written
- Did: spec.md (requirements, design, tasks, review focus); user answers recorded under Decisions
- Result: plan ready for the user's look
- Evidence: features/101-npc-duels-from-the-dialog-window/spec.md
- Next: user confirms the plan; 100 T1 probe first (needs a game run)

## 2026-12-10 17:01 | DECISION | Rewards once, records in the library
- Did: user: results as found / lost / won in the library; gold and XP only once per NPC. spec R6, R7, data shape, T3, RF3 updated
- Result: plan final
- Evidence: spec.md Decisions
- Next: T1 seed and team

## 2026-12-10 17:08 | BUILD | T1-T6 team, bot seat, records and reward, button, start, dev command
- Did: new `Core/Minigames/NpcDuels.lua` (seed, team, refusal, records in the library's learned part, one-time reward, sanitize); `DuelBot.Controller` options `ordered` and `name`; `DuelPick` keeps my uids on the session and names an NPC seat; `Duels.StartNpc`; `Api.DialogNpc`; new `UI/NpcDuelButton.lua` (button outside the dialog window, tooltip, end-of-duel record and chat line); `CreatureLibrary.SanitizePersisted` keeps `duel`; `AzeCaught` sanitizes and resets `npcDuels`; ledger kind `npcduel` names the NPC; `/ggd npcduel`; icons check; TOCs, tests/run.lua; 14 deDE strings; new tests/test_npc_duels.lua (5), test_load button test
- Result: offline green
- Evidence: `luajit tests/run.lua` -> 530 passed, 0 failed
- Next: deploy (TOC change: game restart), user in-game checklist 1-6

## 2026-12-10 17:15 | TEST | QA: a full fight works; the Collection lacks the fought NPCs
- Did: user: "still the menue is missing with in sammlung with all npcs we already fought. did a full fight worked fine." Added R8: Collection section "Duels" (`UI/AzeCaughtPanel.lua`: three section buttons of 94 px, rows won : lost, preview with the NPC's look and record, row tooltip); `NpcDuels.Fought` (newest first), the record keeps `t` (last fight); `Api.DialogNpc` reads the NPC's look (`Catcher.CaptureDisplay("npc")`) into the library; 3 deDE strings; tests: Fought in test_npc_duels, the Duels section in the test_load window flow
- Result: offline green; full fight confirmed in game by the user
- Evidence: `luajit tests/run.lua` -> 530 passed, 0 failed
- Next: user: /reload, checklist 7 (and the open steps)

## 2026-12-10 17:22 | TEST | QA: Duels section works; location, map pin, buttons per section
- Did: user: "that worked - add also the location where the npc was found at and make a quick link to navigate to the map where it is located and mark it there", then "seen and duels shouldnt show release or use as pet". Added R9: `Api.PlayerMapPosition`, `Api.ShowOnMap` (C_Map.SetUserWaypoint + super track, OpenWorldMap or WorldMapFrame:SetMapID, each step in pcall); `Api.DialogNpc` passes my position; `NpcDuels.NoteFound` keeps map, x, y (1/10000); `NpcDuels.Location`; Fought rows carry it; sanitize keeps m/x/y only whole; Collection: tooltip "Found at", "Show on map" button in the switch slot with a chat line. R10: buttons per section (Caught: companion buttons, Duels: map, Seen: none); 5 deDE strings; tests extended
- Result: offline green
- Evidence: `luajit tests/run.lua` -> 530 passed, 0 failed
- Next: user: /reload, checklist 8

## 2026-12-10 17:44 | BUILD | R11 teams of the last duel and their dialog
- Did: user: "track which team has been used on the npc - show a modal overlay dialog with a button below the on map". `NpcDuels.NoteTeams` (called at the duel end in `UI/NpcDuelButton.lua`, before Finish), `LastTeams`, `SanitizeLast` (called by `CreatureLibrary.SanitizePersisted`); `UI/AzeCaughtPanel.lua`: "Duel teams" button in the Release slot (Duels only), teams dialog (dim overlay, 292x330 box, 6+6 rows with 4 ability icons, close X, closes when leaving Duels), `Panel.SelectedDuelRow`; 7 deDE strings; tests in test_npc_duels and test_load
- Result: offline green
- Evidence: `luajit tests/run.lua` -> 530 passed, 0 failed
- Next: user: /reload, fight an NPC, checklist 8-9

## 2026-12-10 17:51 | DONE | QA pass, teams box below the menu, released in 1.5.0
- Did: user: "text is overlapping the menue - besides that looks fine and works fine - cleanup release commit push". The teams dialog box reached into the tab bar: it now starts under the section buttons (`Panel.TEAMS_TOP` -46, rows 16 px, box 278 px; test_load checks it ends inside the 376 px panel). Status done; released as 1.5.0
- Result: offline green
- Evidence: `luajit tests/run.lua` -> 530 passed, 0 failed
- Next: none (balance of NPC teams stays an open question for later QA)
