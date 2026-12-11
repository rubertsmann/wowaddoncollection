# 106 NPC duel dialogue: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 551 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 557 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | click opens the window, not the duel | test_load "boss duel UI runs..." (click: no session, window shown) | IN-GAME | user report 2026-12-11: works as expected | pass | 2026-12-11 |
| R2 | pages, Next, replies; leave/Escape/close/combat | test_load "boss duel UI runs..." (Next stops, fight starts) + "NPC dialogue window opens from /ggd npcdialog..." | OFFLINE | 557 passed | pass | 2026-12-11 |
| R3 | data file, per-meeting pick, generic by tier | test_npc_dialogue "own lines for an entry, the generic of the tier..." | OFFLINE | 557 passed | pass | 2026-12-11 |
| R4 | placeholders, escaping, boss lead left out | test_npc_dialogue "Fill keeps unknown placeholders; names escaped..." | OFFLINE | 557 passed | pass | 2026-12-11 |
| R5 | chat line after a duel | test_npc_dialogue "the line after a duel..." + test_load SayAfter | OFFLINE | 557 passed | pass | 2026-12-11 |
| R6 | Check; Sylvanas 10181 and Archimonde 17968 | test_npc_dialogue "the shipped data file has no problems..." + "Check reports..." | OFFLINE | 557 passed | pass | 2026-12-11 |
| R7 | /ggd npcdialog [id] and the list | test_load "NPC dialogue window opens from /ggd npcdialog..." | OFFLINE | 557 passed | pass | 2026-12-11 |
| R8 | skill guildgames-new-npc-dialogue | `.claude/skills/guildgames-new-npc-dialogue/SKILL.md` written | READ-ONLY | file | - | 2026-12-11 |
| R9 | English data, localized chrome | locale test (Next, "{name} says: {text}" in deDE) | OFFLINE | 557 passed | pass | 2026-12-11 |
| RF1 | `|` in names escaped | test_npc_dialogue Values ("Thr||cffall", "Wolf||r and Bear") | OFFLINE | 557 passed | pass | 2026-12-11 |
| RF2 | unknown placeholder | Fill keeps "{teem}"; Check reports it | OFFLINE | 557 passed | pass | 2026-12-11 |
| RF3 | boss alone / empty team | Values: "no one", "0" | OFFLINE | 557 passed | pass | 2026-12-11 |
| RF4 | combat while open; Start re-checks | test_load OnEvent closes; Reply("fight") goes through NpcDuelButton.Start (prints refusals) | OFFLINE | 557 passed | pass | 2026-12-11 |
| RF5 | longest page fits | layout test "npc dialogue" + 200-char limit in Check | IN-GAME | user report 2026-12-11: works as expected | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [x] `/reload`, `/ggd npcdialog 10181`: window top centre, Sylvanas portrait (or paw fallback), name, page "1/4" or "1/3", arrow bottom right; text wraps inside the box, nothing overlaps.
- [x] Arrow through the pages: on the last page "> For the glory of the duel!" (gold) and "> Forgive me, my Queen." (grey), arrow gone.
- [x] `/ggd npcdialog 17968`: Archimonde, the team names in page 3 (or "no one" if the library is empty).
- [x] Target a vendor, click the duel icon: the generic dialogue opens instead of the duel; "Let's fight!" starts the duel and closes the window.
- [x] Escape, the red X and "Maybe another time." close it without a duel; pulling a mob while it is open closes it.
- [x] Next-page arrow icon (`Interface\Buttons\UI-SpellbookIcon-NextPage-Up`) shows, not a question mark.
- [x] After a duel against Sylvanas (Horde: Undercity): chat "Lady Sylvanas Windrunner says: ...".
- [x] German client: tooltips "Weiter" / "Schließen", chat "... sagt: ..."; dialogue stays English.

## Accepted gaps
- R8 (READ-ONLY skill file): accepted by the user on 2026-12-11 ("106 works fine").
