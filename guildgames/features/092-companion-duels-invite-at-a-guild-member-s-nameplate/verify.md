# 092 Companion duels: invite at a guild member's nameplate: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 448 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 452 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | when the button shows (guild member, range, combat, instance, version, companions) | test_duel_session "can invite: each fact off once hides or greys the button"; test_load "the duel button shows ready, greys with a badge, hides for strangers, reads no range in combat" | OFFLINE | `luajit tests/run.lua` -> 452 passed, 0 failed; in game Q1, Q2 | pass | 2026-12-10 |
| R1b | greyed with a reason | same tests (grey + badge + reason) | OFFLINE | `luajit tests/run.lua` -> 452 passed, 0 failed; in game Q2 | pass | 2026-12-10 |
| R2 | placement: right of the plate, else the target frame; hides on target change / open duel | anchor code; plate stubbed in test_load "the duel button shows ready, greys with a badge, hides for strangers, reads no range in combat" | READ-ONLY | code read; in game Q1, Q3 (plates on and off) | open | 2026-12-10 |
| R3 | click invites, pending ring, refusal chat lines | refusal line and badge: test_load "the duel prompt accepts, Escape declines, it closes when the invite ends; a refusal leaves a badge and a line"; click path READ-ONLY | OFFLINE (refusal) / READ-ONLY (click) | `luajit tests/run.lua` -> 452 passed, 0 failed; in game Q4 (needs a second dev-build member) or Q5 via loop | pass | 2026-12-10 |
| R4 | the prompt: accept/decline, countdown, sound, Escape declines | test_load "the duel prompt accepts, Escape declines, it closes when the invite ends; a refusal leaves a badge and a line" | IN-GAME | `luajit tests/run.lua` -> 452 passed, 0 failed; GuildGames-Dev.lua 10:46:35 `[duel.invited]` + `[duel.prompt] the duel invite prompt was shown` (loop in), user: "seems to work" | pass | 2026-12-10 |
| R5 | option "Duel invites" (default on, off declines) | test_load prompt test (`Duels.Settings().allow` default, off -> no seat) | OFFLINE | `luajit tests/run.lua` -> 452 passed, 0 failed; in game Q6 | pass | 2026-12-10 |
| R6 | tooltip on the button | showTooltip in UI/DuelInvite.lua | READ-ONLY | code read; in game Q2 | open | 2026-12-10 |
| R7 | clean UI: layouts, badges, icon prompt | test_load "duel invite button and prompt layouts do not overlap" | OFFLINE | `luajit tests/run.lua` -> 452 passed, 0 failed; icons and screenshots in game Q7 | pass | 2026-12-10 |
| RF1 | friendly plates off -> target frame | anchor falls back to `Api.TargetFrameAnchor()` | READ-ONLY | code read; in game Q3 | open | 2026-12-10 |
| RF2 | combat: no range read | "reads no range in combat" in test_load "the duel button shows ready, greys with a badge, hides for strangers, reads no range in combat" | OFFLINE | `luajit tests/run.lua` -> 452 passed, 0 failed; - | pass | 2026-12-10 |
| RF3 | opposite faction / instance -> no button | CanInvite cases enemy, instance | OFFLINE | `luajit tests/run.lua` -> 452 passed, 0 failed; - | pass | 2026-12-10 |
| RF4 | recycled plate: the button follows the target | re-anchored to `NamePlateFor("target")` on every refresh and plate event of the target | READ-ONLY | code read; in game Q1 (switch targets) | open | 2026-12-10 |
| RF5 | inviter cancels -> prompt closes | test_load "the duel prompt accepts, Escape declines, it closes when the invite ends; a refusal leaves a badge and a line" (end "left" closes it) | OFFLINE | `luajit tests/run.lua` -> 452 passed, 0 failed; - | pass | 2026-12-10 |

## In-game checklist (things only the user can do)
Dev build, game restarted after the deploy (new files), `/console scriptErrors 1`.
- [ ] Q1 Target a guild member near you (online, out of combat, same dev version, both with a companion): a crossed-swords icon sits right of their nameplate, not over the name or the bar; switching targets moves it to the new target or hides it.
- [ ] Q2 Walk away (> ~28 yd) or enter combat: the icon greys with a small badge; the tooltip says why. A non-member, an enemy or an NPC: no icon.
- [ ] Q3 Turn friendly nameplates off (Ctrl+Shift+V or the interface option): the icon sits right of the target frame instead.
- [ ] Q4 (two dev-build members) Click the icon: a 30 s ring; on the other client the prompt appears top centre with a sound; Decline -> "<name> declined the duel." and a red badge for 3 s; no answer -> "<name> did not answer." and an hourglass.
- [x] Q5 Alone: `/ggd duel loop in`: the prompt shows (icon with ring, name, ✓ and ✗); ✓ starts the pick (chat lines); again, then Escape: the bot's side ends `declined`.
- [ ] Q6 Options > AddOns > GuildGames AZEcaught: "Duel invites: on" toggles to off; with off a real invite (Q4) is declined with no prompt.
- [ ] Q7 Icons render (no green/question-mark squares): Ability_DualWield, StatusIcon-Offline, Ability_Rogue_Sprint, UI-Dialog-Icon-AlertNew, INV_Box_PetCarrier_01, ReadyCheck-Ready/NotReady/Waiting. Screenshot of button and prompt at UI scale 1.0 and the smallest -> evidence/.

## Accepted gaps
- R2, R3 (click), R6, RF1, RF4 and Q1-Q4, Q6, Q7: accepted by the user on 2026-12-10 ("seems to work, next feature"); no second dev-build member for the multi-client checks yet; to be seen again in the 094 QA run
