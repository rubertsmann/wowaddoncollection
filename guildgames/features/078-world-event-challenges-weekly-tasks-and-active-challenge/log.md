# 078 World event challenges (weekly tasks and active challenge): log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-06 01:18 | PLAN | Feature created
- Did: scaffolded `features/078-world-event-challenges-weekly-tasks-and-active-challenge/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-06 01:30 | PLAN | design written (brainstorming), builder check done
- Did: spec.md filled: requirements R1-R16, approach B (own Challenges module reusing the boards' ranking/payout), starting pool, layout sketch, tasks T1-T11; builder-check questions settled in Decisions.
- Result: design waiting for the user's approval; one open question needs the game (UnitPosition("player") outdoors).
- Evidence: spec.md Decisions 2026-12-06
- Next: user approves spec.md (and reports the /dump result), then write the implementation plan.

## 2026-12-06 10:18 | DECISION | user answers to the open questions, build starts
- Did: user answered: two pools; weekly pool grown to 12 (undead30, humans40, rares3, walk5000); active podium 150/100/60; tap-denied kills and travel forms count. spec.md Decisions, starting pool and economy check updated; status in-progress. User asked to implement.
- Result: only game-side questions remain open (UnitPosition outdoors, guild chat from addons, chain window, secret creature type); they go to T12.
- Evidence: spec.md Decisions 2026-12-06 (User, last four lines)
- Next: write the implementation plan, then T1 (`Core/Data/Challenges.lua` + tests).

## 2026-12-06 10:22 | PLAN | implementation plan written
- Did: plan.md written (11 tasks mapped to T1-T12, interfaces per module, Review Focus RF1-RF5 pinned to tasks); spec.md links it.
- Result: waiting for the user to review plan.md and pick an execution method.
- Evidence: baseline `luajit tests/run.lua` -> 307 passed, 0 failed
- Next: user reviews plan.md; then Task 1 (Boards.RankRows).

## 2026-12-06 10:28 | BLOCKED | in-game probe before the build (user asked for throwaway test commands)
- Did: `UI/ChallengeProbe.lua` (dev-only `/ggd ch env|walk|watch|chat|show|clear`, lines kept in `GuildGamesDevDB.challengeProbe`), TOC line after `UI\DevProbe.lua`; probe.md (questions Q1-Q9, 10 steps, results table); plan.md Task 0. Deployed with `python tools/pipeline/deploy.py guildgames --force` (the old linked dev folder had no pipeline marker; links unlinked, repo untouched).
- Result: `luajit tests/run.lua` -> 307 passed, 0 failed; dev copy has `UI/ChallengeProbe.lua` and the TOC line.
- Evidence: deploy output "GuildGames-Dev: 75 files, 75 written, 0 removed"
- Next: user restarts the game and follows probe.md steps 1-10, then says "probe done"; Claude reads GuildGamesDevDB.lua and fills probe.md Results.

## 2026-12-06 10:38 | VERIFY | probe run 1 read from GuildGames-Dev.lua
- Did: read `challengeProbe.lines` (133 lines) from the dev SavedVariables; probe.md Results filled.
- Result: Q1 position readable outdoors and in combat (footDistance kept); Q2 running 3.6 yd per 0.5 s; Q5 LE constants 1/2; Q6 GOSSIP_SHOW + MERCHANT_SHOW with readable npc GUID; Q8 guild chat call ok out of combat; Q9 week key matches; client is deDE. No data: Q3 teleports/loading, Q4 positive movement states, Q5 group events, Q7 kills (watch was off during the fight), quest/trainer events, chat in combat.
- Evidence: WTF/Account/<account>/SavedVariables/GuildGames-Dev.lua, lines 1405.95-1611.12
- Next: user runs probe run 2 (watch on: kills incl. an AoE pull, quest giver, trainer, a group invite, mount + flight path + hearthstone during a walk), then /reload.

## 2026-12-06 10:41 | DECISION | probe closed, throwaway file removed
- Did: read probe run 2 (one teleport sample) and the saved AZEcaught collections (live + dev) for creature type/family/class; probe.md Results Q3 and Q7 and Accepted gaps filled; spec.md Decisions (footDistance kept, jump cap 15, bugs = Spider/Skorpid families, LE constants) and Open questions updated. Removed `UI/ChallengeProbe.lua` and its TOC line, redeployed.
- Result: user accepted the data as enough; unmeasured items (kill gaps, live type in combat, mounted/taxi/swim/dead, loading screens, group events, quest/trainer events, chat in combat) are T12 in-game checks.
- Evidence: `1765.43 walk dt=0.50 step=71.10`; collection type stored 110/115, families only for tameable beasts; `luajit tests/run.lua` -> 307 passed, 0 failed; deploy "74 files, 1 written, 1 removed"
- Next: user picks the execution method (Native or Subagent-driven); then plan.md Task 1 (Boards.RankRows).

## 2026-12-06 10:48 | BLOCKED | passive counters running in the dev build (user plays normally)
- Did: user asked for passive throwaway counters for the accepted gaps. `UI/ChallengeProbe.lua` re-added (dev-only, starts at PLAYER_LOGIN, 0.5 s movement sampler, CheckKill wrapper, event recorder; `/ggd pc`, `/ggd pc chat`, `/ggd pc reset`), TOC line after `UI\DevProbe.lua`, deployed. probe.md section "Passive counters".
- Result: `luajit tests/run.lua` -> 307 passed, 0 failed; smoke run with stubbed client counted kills, gaps, secret family, a 77 yd jump, after-loading sample, gossip npc, combat target.
- Evidence: deploy "GuildGames-Dev: 75 files, 1 written, 0 removed"
- Next: user restarts the game (TOC change), plays, and reports the session ended (after /reload or logout); Claude reads GuildGames-Dev.lua `challengeProbe`, fills probe.md, updates spec Decisions, removes the file, then plan Task 1.

## 2026-12-06 10:53 | DECISION | build now with planned defaults; probe evaluation moved to feature 080
- Did: user: "still go ahead with the implementation and create a follow up feature that checks all these informations from the log and how to cleanup". Feature 080 created (reader + cleanup). Execution: Native (Claude builds every task in this session; recommended, not objected to).
- Result: defaults kept until 080 reports (CHAIN_WINDOW 1.0, cap 15, forms on foot, chat held in combat); plan Task 11 gets the release block for the probe file.
- Evidence: features/080-challenge-probe-evaluation-and-cleanup/spec.md
- Next: plan Task 1 (Boards.RankRows).

## 2026-12-06 10:55 | BUILD | T2 Boards.RankRows (plan Task 1)
- Did: `Core/Data/Boards.lua`: `Boards.RankRows(records, valueOf, myName)`; `Boards.Ranking` rewritten on it; test in `tests/test_boards.lua`.
- Result: boards unchanged; challenges can rank by any value.
- Evidence: RED "attempt to call field 'RankRows' (a nil value)", GREEN `luajit tests/run.lua` -> 308 passed, 0 failed
- Next: plan Task 2 (Challenges.lua pools, rotation, week state, sanitizer).

## 2026-12-06 10:59 | BUILD | T1 part 1: pools, rotation, frozen weeks, saved-state sanitizer (plan Task 2)
- Did: `Core/Data/Challenges.lua` (12 weekly + 4 active entries, WeekIndex, WeekSet, State, Week, SanitizePersisted); wired in `tests/run.lua` PURE_FILES, `GuildGames.toc`, `Core/Game/Events.lua` module list, `AzeCaught.SanitizePersisted`; 31 deDE strings; `tests/test_challenges.lua` (7 tests).
- Result: rotation W50/W51/W52 sets and active wrap as planned; garbage in the saved state dropped alone.
- Evidence: RED "attempt to index local 'Challenges' (a nil value)" (7 failed), GREEN `luajit tests/run.lua` -> 315 passed, 0 failed
- Next: plan Task 3 (counting rules).

## 2026-12-06 11:02 | BUILD | T1 part 2: counting rules (plan Task 3)
- Did: `Challenges.Matches`, `Challenges.FootStep`, `Challenges.Note` (week scope: kills with filters, multikill chain, distinct npcTalk capped 500, foot distance total and stretch, goal completion paid once as ledger kind `challenge`); transient `Challenges.session`; 7 tests.
- Result: grouped events count nothing and break chains; jumps, mounts, map changes and the first sample after loading add 0 yd.
- Evidence: RED "attempt to call field 'Note' (a nil value)" (7 failed), GREEN `luajit tests/run.lua` -> 322 passed, 0 failed
- Next: plan Task 4 (active run state machine).

## 2026-12-06 11:04 | BUILD | T1 part 3: active run (plan Task 4)
- Did: `Challenges.Running/RunOf/CanStart/Start/Tick`; run scope in `Note`; runs kept per week (`weeks[weekKey].run`, DEVIATION from spec R16's single run: last week's finished run must survive a new week's start); sanitizer checks the run against its week; 5 tests.
- Result: one run a week; grouped start refused; counts only inside the timer; group join / time up ends it once; a reload resumes; a run across Monday stays in its start week while its kills count for the new week's tasks.
- Evidence: RED "attempt to call field 'Start' (a nil value)" (5 failed), GREEN `luajit tests/run.lua` -> 327 passed, 0 failed
- Next: plan Task 5 (record section, protocol 2.2, ranking, payout, ledger text).

## 2026-12-06 11:08 | BUILD | T5 + T1 part 4: record section, protocol 2.2, ranking, payout, ledger text (plan Task 5)
- Did: `Challenges.BuildSection/SanitizeSection/Publish/Ranking/Payout/PeerCompletions`; `Games.Sanitize` + `NON_PLAY_SECTIONS` (challenges dropped alone); `PROTOCOL_MINOR = 2` (Init, tests/run.lua, test_load pin); `Model` ledger kind `challenge`; docs/protocol.md section; 3 deDE strings; 6 tests in test_challenges, 1 in test_games_sync.
- Result: forged sections lose only the bad parts; podiums paid once after Boards.Ended; peers' completions announced once with a silent first sight.
- Evidence: RED 7 failed ("attempt to call field 'BuildSection'", "attempt to index field 'challenges'"), GREEN `luajit tests/run.lua` -> 334 passed, 0 failed
- Next: plan Task 6 (Api reads).

## 2026-12-06 11:12 | BUILD | T3 Api reads (plan Task 6)
- Did: `Core/Game/Api.lua`: `IsGrouped`, `PlayerPosition`, `MovementState`, `NpcID`, `InCombat`, `SendGuildChat` (local `flag` read: a plain nil is false, a secret or error is unknown, a missing function is false); test in `tests/test_load.lua`. The position check the plan put here was answered by the probe (probe.md Q1), so no BLOCKED entry.
- Result: unknown group/combat state counts as grouped/in combat; secret movement state counts as not on foot; no position inside instances.
- Evidence: RED "attempt to call field 'IsGrouped' (a nil value)", then RED "a plain nil is 'no' on this client" (own bug caught), GREEN `luajit tests/run.lua` -> 335 passed, 0 failed
- Next: plan Task 7 (ChallengeTracker + kill hook).

## 2026-12-06 11:16 | BUILD | T4 ChallengeTracker + kill hook (plan Task 7)
- Did: `Core/Game/ChallengeTracker.lua` (kills via ENEMY_KILLED, dialogs, 0.5 s foot sampler, countdown, run end on group join, record writes, payout + peer check every 60 s, guild chat queue: out of combat, one line per 10 s, toggle); `Catcher.CheckKill` fires `ENEMY_KILLED`; `Challenges.Settings` (db.ui.challenges); TOC after Catcher, Events.lua module list + start at PLAYER_LOGIN; 7 deDE strings; `tests/test_challenge_tracker.lua` (7 tests, stubbed client).
- Result: a kill counted by AZEcaught reaches the challenges with its type/family/class; a group join mid-run ends it once and publishes f=1; a group join in the countdown keeps the week's run.
- Evidence: RED "cannot open Core/Game/ChallengeTracker.lua" (7 failed), GREEN `luajit tests/run.lua` -> 342 passed, 0 failed
- Next: plan Task 8 (bottom bar, seventh icon, banner/countdown/HUD, options toggles).

## 2026-12-06 11:26 | BUILD | T6 + T7 bottom bar, seventh icon, banner, options (plan Task 8)
- Did: `UI/Window.lua` (BOTTOM_BAR_HEIGHT 20, window 300 x 420, stage ends above the bar, `UI.Layout`, ScaleForCorner over 420); `UI/GamesTab.lua` (seventh icon `challenges`, saved key accepted, balance in the bottom bar); `UI/ChallengeBanner.lua` (banner queue 5 s / 10 + "+N more", countdown, run HUD, peer names escaped); `UI/AzeCaughtOptions.lua` (Challenges section: chat, banner, sound); 13 deDE strings; tests `tests/test_challenges_ui.lua` (4) and 2 in `tests/test_load.lua` (layout, toggles).
- Result: no overlap in the header or bottom row (table + simulator); balance shows in the bar.
- Evidence: RED (layout "expected 7, got 6", banner file missing, toggles nil), GREEN `luajit tests/run.lua` -> 347 passed, 0 failed; `tools/wow-sim.ps1 -Lua evidence/sim-window-{1.0,0.6}.lua` -> 0 Lua errors, measured rects (relative): games 26-226, sidebar 241-265, close 269-298, bar 40-278 under the stage (20-392), balance text centred in the bar. Shots `evidence/window-{1.0,0.6}.webp` (the idle window is drawn almost transparent in the sim; the numbers are the evidence).
- Next: plan Task 9 (challenges panel, Model helpers, sidebar ranking).

## 2026-12-06 11:35 | BUILD | T8 + T9 challenges panel, progress overlay, sidebar (plan Task 9)
- Did: `UI/ChallengesView.lua` (TOC after GamesTab: title + week time left, 4 task rows with bar/progress/reward/check, active card with Start and status, progress overlay); `Core/View/Model.lua` (`ChallengeRows(myName, now, records)`, `ChallengeTimeLeft`, `ChallengeProgressRows`); `UI/GamesTab.lua` (panel build, `RefreshChallengeBoard`: this week's run ranking with podium rewards, day/week buttons hidden); 17 deDE strings. Tests: 3 in test_games_model, 2 in test_challenges_ui, 1 in test_games_ui.
- Result: rows show "14 / 20" / fill 0.7, "best 4 (#3)", done = check + full bar; Friday 20:00 UTC -> "2d 4h"; a task click opens every member sorted with my row marked; Start calls BeginCountdown; grouped shows the solo refusal and disables Start.
- Evidence: RED (Model helpers nil, ChallengesView.lua missing, overlay "content" nil), GREEN `luajit tests/run.lua` -> 353 passed, 0 failed; simulator `evidence/sim-panel-{list,overlay}.lua` -> 0 Lua errors, shots `evidence/panel-list.webp` (tasks, bars, rewards, card: the sim character is in a party, so the card shows the solo refusal) and `evidence/panel-overlay.webp` (members sorted, mine highlighted).
- Next: plan Task 10 (skill guildgames-new-challenge).

## 2026-12-06 11:37 | BUILD | T10 skill guildgames-new-challenge (plan Task 10)
- Did: `.claude/skills/guildgames-new-challenge/SKILL.md` (ask, entry fields, locales, family names localized, rotation/append-only/retired, checks, new metric in 7 steps). Dry run: followed it to add `wolves25` (kills, family wolves) and reverted.
- Result: the dry run caught a missing step: "rotation takes 4 weekly..." pins the week sets and fails on any pool change (2026-W53 moved); the skill now says to update it on purpose. Without the deDE lines the locale test failed as the skill says.
- Evidence: dummy without deDE -> 351 passed, 2 failed (rotation, locale); with deDE -> 352 passed, 1 failed (rotation, as now documented); reverted -> `luajit tests/run.lua` 353 passed, 0 failed
- Next: plan Task 11 (docs, CHANGELOG 1.3.0 unreleased, verify.md, doc.md, release block, status verifying).

## 2026-12-06 11:41 | DOC | T11 docs, verification matrix, status verifying (plan Task 11)
- Did: README (Challenges section, balance in the bottom bar), CHANGELOG (Unreleased), doc.md, verify.md (R1-R16, RF1-RF5, in-game checklist, release block), spec (status verifying, R12/R13 to what is built, DEVIATION + release block under Decisions), INDEX 078 -> verifying. While checking R13: the active card did not open the overlay; added (test RED "OnMouseUp nil" -> GREEN). docs/status.md does not exist; protocol.md 2.2 section re-checked.
- Result: OFFLINE rows pass; everything the game must show is NOT-VERIFIED with exact steps in verify.md.
- Evidence: `luajit tests/run.lua` -> 353 passed, 0 failed
- Next: final whole-branch review (fresh reviewer), one fix pass. Then the user runs the in-game checklist in verify.md. Release blocked until feature 080 removes `UI/ChallengeProbe.lua`.

## 2026-12-06 11:51 | TEST | final whole-branch review and fix pass
- Did: fresh reviewer over the whole change ("With fixes": 1 Critical, 3 Important, 8 Minor). Fixed: kept weeks pruned by age (current and 2 before) at load, on use and before the payout; a paid mark is kept while its week is kept (the double payout was reproduced first); the HUD listens to CHALLENGES_CHANGED and the tracker fires it at login for a resumed run; peer completions are only this week's and the first 120 s after login are a silent catch-up; a login republishes when my record is behind the local state (`Challenges.Behind`). Minors deferred (ledger, final message).
- Result: 5 new tests RED for the reviewer's reasons, then GREEN.
- Evidence: RED "W50 is not paid again: expected 1, got 2", "old news is silent: expected 0, got 1", "expected 7, got 5", HUD nil; GREEN `luajit tests/run.lua` -> 358 passed, 0 failed; dev copy redeployed.
- Next: the user runs the in-game checklist in verify.md (restart the game: the TOC changed). Feature 080 (probe evaluation, cleanup) waits for the user's play session report. No release while UI/ChallengeProbe.lua exists.

## 2026-12-06 12:56 | BUILD | multikill in progress on screen, "multikill" naming (user request)
- Did: `Challenges.MultikillState(clock)` (count, time left in the window, best to beat; only with a multikill task this week or a multikill run, run first); tracker fires `CHALLENGE_MULTIKILL` after a counted kill; `UI/ChallengeBanner.lua` shows "Multikill x<n> (best <b>)" over a bar drained every frame, hidden when the window ran out; "Chain reaction" renamed "Multikill rush" with a multikill description (deDE too); 078 R12 + decision, 083 V16, CHANGELOG. Dev copy deployed.
- Result: 4 new tests (2 pure, tracker, UI) RED -> GREEN.
- Evidence: RED "MultikillState nil", "expected 2, got 0", "multikill nil"; GREEN `luajit tests/run.lua` -> 373 passed, 0 failed
- Next: in game 083 V16 (and V6). Note the probe: no two kills closer than 3.6 s so far, so a 1.0 s window may be hard to reach; 080 E1 decides CHAIN_WINDOW after an AoE pull.

## 2026-12-06 12:59 | BUILD | guild chat announcement opt-in, default off (user request)
- Did: `Challenges.Settings` chat defaults off (`settings.chat == true`), banner/sound stay on; tests in test_load (defaults) and test_challenge_tracker (nothing posted until turned on); 078 spec decision + doc, 083 V10 (check off first, then turn on), README, CHANGELOG. Dev copy deployed.
- Result: RED "chat default: expected false, got true", "expected 0, got 1" -> GREEN.
- Evidence: `luajit tests/run.lua` -> 373 passed, 0 failed
- Next: in game V10/V12. The dev database already saved chat=on from earlier sessions: turn it off once in the options to start V10 from the default.

## 2026-12-06 18:52 | DEVIATION | goal tasks count past their target, goal podium after the week
- Did: user decision (spec Decisions, R4, R15). Core/Data/Challenges.lua: goal maximum = metric maximum (kills 10000, NPCs 500, yards 1000000), counting goes on after done, Payout ranks goal tasks at/past the target (BEST_REWARDS, paid mark "<id>+:<weekKey>"), PeerCompletions uses >= target. Core/View/Model.lua: "25 / 20 (#2)" and a podium line in the task tooltip (UI/ChallengesView.lua, deDE). Docs: README, CHANGELOG, docs/protocol.md, doc.md, 083 V14.
- Result: tests first (3 new, 4 changed expectations), then the code.
- Evidence: `luajit tests/run.lua` -> 376 passed, 0 failed.
- Next: in-game check of a goal task past its target (083 V2), payout at the week end (083 V14).
