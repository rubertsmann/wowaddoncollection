# 101 NPC duels from the dialog window: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 524 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 530 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | button on every dialog window, dimmed with reason | test_load "NPC duel button sits outside ..."; in-game steps 1-2 | OFFLINE (layout, texts) / NOT-VERIFIED (look) | 530 passed | open in game | 2026-12-10 |
| R2 | seed npc:map:level, same team everywhere | test_npc_duels "same NPC, same team ..." | OFFLINE | 530 passed | pass | 2026-12-10 |
| R3 | team size, levels, abilities | test_npc_duels "same NPC, same team ..." | OFFLINE | 530 passed | pass | 2026-12-10 |
| R4 | tooltip preview | test_load (TooltipLines); in-game step 1 | OFFLINE / NOT-VERIFIED | 530 passed | open in game | 2026-12-10 |
| R5 | fight on the engine vs the bot, NPC team in order | test_npc_duels "a whole fight ..."; in-game step 3 | OFFLINE / NOT-VERIFIED | 530 passed | open in game | 2026-12-10 |
| R6 | reward once: XP + coins on the first win | test_npc_duels "records ... once per character" | OFFLINE | 530 passed | pass | 2026-12-10 |
| R7 | records found/lost/won in the library | test_npc_duels "records ...", "stored records ..." | OFFLINE | 530 passed | pass | 2026-12-10 |
| R8 | Collection > Duels: fought NPCs, newest first, record, look | test_npc_duels "records ..." (Fought), test_load window flow (Duels section); in-game step 7 | OFFLINE / NOT-VERIFIED (look) | 530 passed | open in game | 2026-12-10 |
| R9 | location kept, shown, map pin | test_npc_duels "records ..." (Location, Fought), "stored records ..." (sanitize); test_load (ShowSelectedOnMap runs); in-game step 8 | OFFLINE / NOT-VERIFIED (map pin) | 530 passed | open in game | 2026-12-10 |
| R10 | section buttons only for their section | test_load window flow (Caught / Seen / Duels buttons) | OFFLINE | 530 passed | pass | 2026-12-10 |
| R11 | last duel's teams kept and shown | test_npc_duels "records ..." (NoteTeams, LastTeams, SanitizeLast), test_load window flow (dialog opens, rows, closes with the section); in-game step 9 | OFFLINE / NOT-VERIFIED (look) | 530 passed | open in game | 2026-12-10 |
| RF1 | object or player dialog: no button | Api.DialogNpc needs a Creature GUID (READ); in-game step 4 | READ-ONLY / NOT-VERIFIED | - | open in game | 2026-12-10 |
| RF2 | level 1 / 100 NPC still gets a team | "same NPC, same team ..." (1 and 6 creatures) | OFFLINE | 530 passed | pass | 2026-12-10 |
| RF3 | second win pays nothing | "records ..." | OFFLINE | 530 passed | pass | 2026-12-10 |
| RF4 | combat or abort: no result | "records ..." (no winner counts nothing); in-game step 5 | OFFLINE / NOT-VERIFIED | 530 passed | open in game | 2026-12-10 |
| RF5 | dialog closes during the fight: the duel goes on | the duel is not tied to the window (READ); in-game step 3 | READ-ONLY / NOT-VERIFIED | - | open in game | 2026-12-10 |

## In-game checklist (things only the user can do)
Restart the game first (new files in the TOC), dev build.
- [ ] 1. Talk to a vendor, an innkeeper, a quest giver and a trainer: a crossed-swords icon right outside each window's right edge, below its title; tooltip "Companion duel with <name>", the team (count, level range, creatures with level and type), "Met n times, won 0, lost 0", "First win: ... and XP for your team (once)."
- [ ] 2. In combat or during a duel the icon is grey and the tooltip says why; clicking prints the reason.
- [ ] 3. Click it: the team pick opens; pick, fight; the battle view names the NPC as the opponent; close the dialog during the fight: the duel goes on.
- [ ] 4. A mailbox or a player's trade/inspect window: no icon.
- [ ] 5. Win: chat "You beat <name>: <coins> and <xp> XP ..."; the wallet history shows "NPC duel won: <name>". Win again: "again (the reward is given once)"; lose: "<name> won the duel."; the tooltip counts won/lost.
- [x] 3a. (user QA 2026-12-10: "did a full fight worked fine")
- [ ] 7. Collection: three buttons Caught / Seen / Duels side by side, not overlapping (German too); Duels lists the NPCs you fought, won:lost per row, newest first; hovering shows its model (for NPCs whose dialog you opened after this update), name, level and record, and a tooltip with met/won/lost, the last duel and the reward state.
- [x] 7. (user QA 2026-12-10: "that worked")
- [ ] 8. Talk to an NPC you fought (its place is kept from now on): Collection > Duels, its tooltip says "Found at <zone> (x, y)"; select it, "Show on map" (in the Make companion slot): the world map opens on that zone with the game's map pin on the NPC, and chat says "Map pin set: ...". Seen shows no buttons; Duels only "Show on map"; Caught the companion buttons.
- [x] (user QA 2026-12-10: "text is overlapping the menue - besides that looks fine and works fine": the teams box reached into the tab bar, moved below the section buttons)
- [ ] 9. Fight an NPC, then Collection > Duels, select it: "Duel teams" below "Show on map" opens a dialog over the panel: "Last duel against <name>: won/lost", when, its team (name, level, type, 4 ability icons) and your team; knocked out creatures grey with "out"; hovering an icon names the ability; the X closes it; switching to Seen closes it. Nothing overlaps (German too).
- [ ] 6. The same NPC shows the same team after /reload; `/ggd npcduel` with a target prints the team and starts a duel.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
