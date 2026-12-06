# 083 Challenges in-game validation and release gate: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-06 12:07 | PLAN | Feature created
- Did: scaffolded `features/083-challenges-in-game-validation-and-release-gate/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-06 12:16 | BUILD | T1-T4 dev helpers, release gate, deploy
- Did: `Core/Data/Challenges.lua` (devRunSeconds, ResetWeek, ResetRun, StateLines); `UI/ChallengeDev.lua` (TOC after DevProbe: /ggd ch state, week, reset week|run, run short, peer, pay, v); `Core/Game/ChallengeTracker.lua` (peer check reads simulated members in the dev build only, `InQuiet`); `tests/test_challenge_dev.lua` (9), `tests/test_release_gate.lua` (2), test_load (ch command only in the dev build). Dev copy deployed.
- Result: helpers work offline; the gate blocks 1.3.0 until 083 is done and the probe is gone (proven by bumping the TOC to 1.3.0: 3 blockers named, then restored to 1.2.1).
- Evidence: RED (ChallengeDev.lua missing, StateLines/ResetWeek nil, short run 300 s), GREEN `luajit tests/run.lua` -> 369 passed, 0 failed
- Next: the user restarts the game (TOC changed) and works through V1-V15 with `/ggd ch v <step> ok|fail [note]`; I read `challengeValidation` from GuildGames-Dev.lua and fill the verify rows (T5).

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

## 2026-12-06 18:42 | BUILD | multikill display fades out after a broken chain
- Did: UI/ChallengeBanner.lua keeps the last count with an empty bar and fades it out over 2.5 s; a kill during the fade shows at full strength again. Two tests in tests/test_challenges_ui.lua; V16 text, CHANGELOG.
- Result: user request after the in-game look at the multikill bar.
- Evidence: `luajit tests/run.lua` -> 374 passed, 0 failed; deploy: GuildGames-Dev 1 written.
- Next: user checks V16 in game (`/reload`), then the validation session (T5).

## 2026-12-06 18:56 | DONE | released as 1.3.0 on the user's acceptance
- Did: the user accepted the dev-copy checks and asked for the release; 080 closed (probe removed); verify.md accepted gaps.
- Result: the release gate test passes with the 1.3.0 TOC (083 done, probe gone).
- Evidence: release commit and suite line in the 1.3.0 release report.
- Next: the open steps (V3, V6, V9, V10, V13, V14, V15) on the live version; bugs go to bug-workflow.
