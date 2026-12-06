# 078 World event challenges (weekly tasks and active challenge): verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 307 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 358 passed, 0 failed

Test files: `tests/test_challenges.lua` (pure rules, prefix "challenges:"), `tests/test_challenge_tracker.lua` ("tracker:"),
`tests/test_challenges_ui.lua` ("challenges ui:"), plus the named tests in test_games_model, test_games_ui, test_games_sync,
test_boards and test_load. Simulator: `tools/wow-sim.ps1` with `evidence/sim-*.lua`, 0 Lua errors each.

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Two pools, entry fields | "challenges: pools are valid" | OFFLINE | suite line above | pass | 2026-12-06 |
| R2 | Weekly rotation, frozen set | "challenges: rotation takes 4 weekly in series and wraps; active wraps every 4", "a retired entry is skipped...", "the week set is frozen once seen", "week index counts from 2026-W50 across the year end" | OFFLINE | suite | pass | 2026-12-06 |
| R3 | Solo only | "challenges: nothing counts while grouped and nothing catches up", "tracker: a kill counted by AZEcaught reaches the challenges..." (grouped kill), "load: challenge reads ... survive secrets and missing functions" (unknown = grouped); in game: T12 | OFFLINE (rules) / NOT-VERIFIED (client group state) | suite | partial | 2026-12-06 |
| R4 | Goal tasks complete and pay once | "challenges: a goal completes once, is capped and pays once" | OFFLINE | suite | pass | 2026-12-06 |
| R5 | Best-of podium after the week | "challenges: best-of and run podiums paid once after the week ended" | OFFLINE | suite | pass | 2026-12-06 |
| R6 | Run start, countdown, grouped refusal | "challenges: one run a week; grouped start refused", "tracker: a grouped start is refused", "tracker: a group join during the countdown cancels it and keeps the week's run", "challenges ui: the countdown shows 3, 2, 1, Go..." | OFFLINE | suite | pass | 2026-12-06 |
| R7 | Run end, /reload, logout, Monday | "challenges: a run counts only inside its timer and ends once", "joining a group ends the run...", "a /reload mid-run resumes; a login past the end time ends it", "a run across the Monday reset...", "tracker: a group join mid-run ends it once and publishes it" | OFFLINE | suite | pass | 2026-12-06 |
| R8 | Metrics kills / multikill / npcTalk / footDistance | "challenges: bug family filter in enUS and deDE...", "multikill chains kills seen within 1.0 s", "talking to the same NPC twice counts once...", "foot distance drops jumps, mounts...", "a stretch ends after 3 s still...", "tracker: a kill...", "tracker: a dialog...", "tracker: position samples..." | OFFLINE (rules + stubbed client) / NOT-VERIFIED (real client values, see 080) | suite | partial | 2026-12-06 |
| R9 | New metric = tracker + entries | skill section 4, dry run (feature log, T10) | OFFLINE | log entry T10 | pass | 2026-12-06 |
| R10 | Progress synced | "challenges: section round trip and garbage dropped alone", "publish waits 30 s unless forced", "games sync: a 2.2 challenges section survives Games.Sanitize..."; two members: T12 | OFFLINE / NOT-VERIFIED (MULTI-CLIENT) | suite | partial | 2026-12-06 |
| R11 | Announcements + toggles | "tracker: my completions go to guild chat out of combat, at most one line per 10 s", "challenges ui: other members' completions make a banner...", "challenges ui: 30 completions at once...", test_load (toggles); in game: the chat line really posts, a peer banner | OFFLINE / NOT-VERIFIED | suite | partial | 2026-12-06 |
| R12 | Bar fill/check, HUD, countdown | "games model: challenge rows show goal progress...", "challenges ui: the run HUD shows...", "the countdown shows..." | OFFLINE / NOT-VERIFIED (look) | suite | partial (no glow, see spec DEVIATION) | 2026-12-06 |
| R13 | Seventh icon, bottom bar, panel, overlay, sidebar | "load: the window layout has no overlapping controls...", "challenges ui: the panel lists the week's tasks...", "challenges ui: while grouped...", "games ui: the Challenges game shows this week's run ranking..."; simulator geometry and shots | OFFLINE + simulator | `evidence/window-{1.0,0.6}.webp`, `evidence/panel-{list,overlay}.webp`, log entries T6/T7 and T8 | pass (sim) / in game NOT-VERIFIED | 2026-12-06 |
| R14 | Skill | `.claude/skills/guildgames-new-challenge/SKILL.md`, dry run with a dummy entry | OFFLINE | log entry T10 | pass | 2026-12-06 |
| R15 | Record section, protocol 2.2 | "challenges: section round trip and garbage dropped alone", "games sync: a 2.2 challenges section...", "load: all TOC files..." (PROTOCOL_MINOR 2) | OFFLINE | suite | pass | 2026-12-06 |
| R16 | Local state, sanitized, 3 weeks | "challenges: only the 3 newest weeks are kept", "garbage in the saved state is dropped alone" | OFFLINE | suite | pass | 2026-12-06 |
| RF1 | Group mid-run/countdown, /reload, logout, Monday | R6/R7 tests above; in game T12 | OFFLINE / NOT-VERIFIED | suite | partial | 2026-12-06 |
| RF2 | Rollover, wrap, newer peer's unknown ids | rotation tests, "section round trip and garbage dropped alone" (unknown id skipped) | OFFLINE | suite | pass | 2026-12-06 |
| RF3 | Teleport/portal/taxi/knockback/death | "foot distance drops jumps, mounts, map changes and the first sample after loading"; probe 078 (teleport jump measured); taxi/death: feature 080 E3/E4 | OFFLINE / NOT-VERIFIED | suite, `probe.md` | partial | 2026-12-06 |
| RF4 | Same NPC repeated, AoE, grouped then leave | "talking to the same NPC twice counts once", "nothing counts while grouped and nothing catches up", "multikill chains..."; AoE gaps: feature 080 E1 | OFFLINE / NOT-VERIFIED | suite | partial | 2026-12-06 |
| RF5 | 30 completions at once | "challenges ui: 30 completions at once...", "peer completions are announced once, first sight is silent", "best-of and run podiums paid once" | OFFLINE | suite | pass | 2026-12-06 |

## In-game checklist (things only the user can do)
Deploy the dev copy (`python tools/pipeline/deploy.py guildgames`, restart the game: the TOC changed), `/console scriptErrors 1`, open `/ggd` > Challenges.
- [ ] Solo: kill 3 enemies that fought you -> the matching kill tasks of the week count up (W49: undead, humanoids); join a group, kill 2 -> no change; leave, nothing catches up.
- [ ] deDE client: a spider/scorpid kill counts for the bugs task (the bugs task is in 2026-W50, from Monday 2026-12-07; this week 2026-W49 has undead, humanoids, rares, walk 5000).
- [ ] AoE pull of 3+ mobs -> multikill best >= 2 (feature 080 E1 tells whether 1.0 s fits).
- [ ] Talk to a gossip NPC, a quest giver, a vendor and a trainer -> +1 each; the same vendor again -> no change.
- [ ] Walk 100 yd -> about +100 in a walk task; mount, taxi, portal, death run-back -> no foot yards.
- [ ] Start the run: "3, 2, 1, Go!" and the HUD; /reload mid-run -> HUD continues; accept a group invite mid-run -> run ends, score kept, card shows "Your score".
- [ ] A completion posts "[GuildGames] Name completed ...!" in guild chat (out of combat, no blocked-action dialog).
- [ ] Second member: their completion shows a banner on my screen; their progress in the task overlay and the run ranking in the sidebar.
- [ ] Window: the balance in the bottom bar, wallet opens on click, seven icons, nothing overlaps at scale 1.0 and the smallest scale.
- [ ] Options page: the three Challenges toggles switch and stick after /reload.

## Release block
- `UI/ChallengeProbe.lua` (throwaway passive counters) and its TOC line must be gone before any release (feature 080 R4/R5).

## Accepted gaps
- (none yet)
