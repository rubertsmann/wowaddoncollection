# 080 Challenge probe evaluation and cleanup: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-06 10:52 | PLAN | Feature created
- Did: scaffolded `features/080-challenge-probe-evaluation-and-cleanup/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-06 10:53 | PLAN | spec written, reader ready
- Did: spec.md (R1-R5: reader, E1-E7 questions, NOT-VERIFIED rule, cleanup steps, release block); `read_probe.lua` written (E1 chains per window from gaps under 5 s, E2 reads, E3 steps per state, E4 jumps/loading, E5 group, E6 dialogs, E7 chat).
- Result: reader prints every block on simulated data; the real file has no passive data yet (sessions not played).
- Evidence: `luajit features/080-.../read_probe.lua <scratch>/fake.lua` -> "sessions=1 kills=2 jumps=2 events=3", window lines, step table
- Next: wait for the user to report a finished play session, then T2 (run the reader, fill 078 probe.md).

## 2026-12-06 12:14 | VERIFY | first play session read (9 sessions in the dev SavedVariables)
- Did: `luajit features/080-challenge-probe-evaluation-and-cleanup/read_probe.lua GuildGames-Dev.lua` (file 2026-12-06 12:12).
- Result: E2 answered (type readable for 16/16 kills live and stored, family nil only for non-family creatures; 201 combat samples, no secret). E3 answered (foot avg 2.90 yd max 7.06 per 0.5 s; travel form "form16" max 5.38 counts as on foot per the user's decision; taxi steps up to 612 yd excluded by state; swim 15 samples). E4 partly (one afterLoading sample). E6 answered (all dialog events carry an NPC id; QUEST_COMPLETE/QUEST_PROGRESS/TAXIMAP_OPENED fire too and are not counted). Not yet: E1 (no kill gap under 3.6 s: no AoE pull), E5 (never grouped), E7 (no guild chat test).
- Evidence: read_probe output: killLive.type.readable 16, combatTarget.samples 201, foot n=3159 max=7.06, form16 max=5.38, dialog.GOSSIP_SHOW.npc 41.
- Next: a session with an AoE pull of 3+ mobs, a group join/leave, and one guild chat line in and out of combat (these overlap with 083 V3, V6, V9, V10). Then T3 decisions and T4 cleanup.

## 2026-12-06 18:56 | DONE | probe removed, open questions handed to the live validation
- Did: last read (18 sessions, 55 kills: still no AoE pull, no group, no chat test); deleted `UI/ChallengeProbe.lua` and
  its `GuildGames.toc` line; verify.md filled; E1/E5/E7 accepted as gaps by the user, defaults kept.
- Result: `grep -rn "ChallengeProbe\|challengeProbe\|/ggd pc" Core UI Locales GuildGames.toc` empty.
- Evidence: see the 1.3.0 release entry in 083 log.md for the suite line.
- Next: none here; watch multikill chains (E1) and grouped play (E5) in the live data of 078.
