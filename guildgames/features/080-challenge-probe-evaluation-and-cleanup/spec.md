# 080 Challenge probe evaluation and cleanup: spec

- Status: done
- Created: 2026-12-06
- Target version: before the 078 release (dev only, nothing ships)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | parent: [078 spec](../078-world-event-challenges-weekly-tasks-and-active-challenge/spec.md), [078 probe](../078-world-event-challenges-weekly-tasks-and-active-challenge/probe.md)

## Goal
Read the passive challenge probe's counters from the dev SavedVariables after the user's play sessions, turn them into
decisions for 078 (chain window, filters, foot-distance rules, events, guild chat), and remove every trace of the probe
before 078 is released.

## Why (from the user)
078 is built now with the planned defaults; the gaps the first probe left open are measured passively while playing
("I will report back sometimes that the training session has been ended"). This feature holds how those results are
checked and how the probe is cleaned up, so nothing is forgotten.

## Requirements
- R1: `read_probe.lua` (this folder, dev only) reads `GuildGames-Dev.lua` and prints one block per question; rerunnable
  after each session: `luajit features/080-challenge-probe-evaluation-and-cleanup/read_probe.lua "<path to GuildGames-Dev.lua>"`
  (run from `guildgames/`).
- R2: Each question below gets a result line in 078 `probe.md` (Passive counters table) and, where it changes a value,
  a 078 spec.md Decision plus the code/data change in the 078 modules:
  | Q | Question | Counter | Decides (078) |
  |---|---|---|---|
  | E1 | Gaps between counted kills of one pull | `kills` ring gaps, `killGap.*`; longest chain per window 0.5/1.0/1.5/2.0/3.0 s | `Challenges.CHAIN_WINDOW` |
  | E2 | Creature type/family/classification readable in combat and at the kill | `combatTarget.*`, `killLive.*`, `killStored.*` | kill filters read the stored entry (keep) or need a live read |
  | E3 | Step length per movement state (foot, forms, mounted, taxi, swimming, flying, dead/ghost, vehicle) | `steps.<state>` | `FOOT_JUMP_CAP`, which states count as on foot |
  | E4 | Loading screens and teleports | `jumps` ring (`afterLoading`, `instanceChange`, `jump`) | first sample after loading dropped, cap |
  | E5 | Group events and `IsInGroup(1/2)` while grouped | `events` GROUP_*, `event.GROUP_*` | `Api.IsGrouped`, run stop events |
  | E6 | Quest giver / trainer dialogs and NPC ids | `dialog.<EVENT>.<npc|otherGuid|noGuid>` | npcTalk event list |
  | E7 | Guild chat in combat (manual `/ggd pc chat`) | `chat.combat.*` plus the user's answer (line shown, dialog) | announcements held until out of combat (keep or drop) |
- R3: A question without data after the user says the sessions are over is written as `NOT-VERIFIED` in 078 verify.md
  with the planned default kept; never guessed.
- R4: Cleanup, all in one step, after the user says the probe is no longer needed (at the latest before the 078
  release): delete `UI/ChallengeProbe.lua`, remove its line from `GuildGames.toc`, redeploy
  (`python tools/pipeline/deploy.py guildgames`; the TOC change needs a game restart), suite green, and
  `grep -rn "ChallengeProbe\|challengeProbe\|/ggd pc" Core UI Locales GuildGames.toc` is empty. The dev saved key
  `GuildGamesDevDB.challengeProbe` is removed by `/ggd pc reset` before the file is deleted, or left alone (the store
  keeps unknown top-level keys and nothing reads it; live `GuildGamesDB` never had it).
- R5: The release check of 078 (release skill) fails while `UI/ChallengeProbe.lua` exists: noted in the 078 log and
  in 078 plan.md Task 11.

## Non-goals
- No new probe questions; no change to the live build.
- No automated tests for `read_probe.lua` (a dev reading aid, not shipped).

## Design
- Files: `features/080-.../read_probe.lua` (new, dev reading aid). Cleanup touches `UI/ChallengeProbe.lua` (deleted),
  `GuildGames.toc` (line removed). Decisions land in the 078 files and modules (`Core/Data/Challenges.lua` constants,
  `Core/Game/ChallengeTracker.lua` event list, `Core/Game/Api.lua` reads).
- Data shape change: none (dev saved key only). Message shape change: none.

## Tasks
- [x] T1 (S): `read_probe.lua`. Verify: runs on the current `GuildGames-Dev.lua` and prints E1-E7 blocks.
- [x] T2 (S): after each reported session: run it, fill 078 probe.md, log entry. Verify: probe.md rows filled.
- [x] T3 (M): apply the decisions (constants, event list, on-foot states) in the 078 code + tests. Verify: suite green.
- [x] T4 (S): cleanup (R4). Verify: grep empty, suite green, deploy output.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a session with no kills / no group / no taxi -> the question stays NOT-VERIFIED, not "fine". Pinned by: T2.
2. RF2: kills of separate pulls far apart inflate "more" gaps; the chain window is read from chains inside pulls
   (gaps under 5 s), not from all gaps. Pinned by: T1.
3. RF3: the probe still wraps `Catcher.CheckKill` when 078 adds its own hook: both must see each kill (the probe
   wraps at load, 078 fires `ENEMY_KILLED` inside the original). Pinned by: T3 (a kill shows in both).
4. RF4: the release is built with the probe still in the TOC. Pinned by: R5, T4.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: n/a, nothing sent.
- [x] Stored data: dev-only key `challengeProbe` in `GuildGamesDevDB`; schema unchanged; live DB untouched.
- [x] Trust model: n/a, local reads only.
- [x] Localization: n/a, dev-only English.
- [x] Load order: probe after `UI\DevProbe.lua` (Catcher loaded before it); removed in T4.
- [x] Packaging: `features/` is not shipped; the probe file is under `UI` and would ship: R5 blocks that.
- [x] Tests: suite must stay green with and without the probe file.
- [x] Docs: 078 probe.md, verify.md, log.md; this doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-06 User: build 078 now; check the probe results in a follow-up feature that also covers the cleanup.
- 2026-12-06 Claude: 078 keeps its planned defaults (`CHAIN_WINDOW` 1.0, cap 15, travel forms on foot, announcements
  held in combat) until E1-E7 say otherwise.
- 2026-12-06 User: the helper is no longer needed ("cleanup helper ... we will use the live version and data now to
  further validate"). The probe is removed; E1 (AoE gaps), E5 (grouped) and E7 (guild chat in combat) have no data,
  so the planned defaults stay (`CHAIN_WINDOW` 1.0, `Api.IsGrouped`, chat held in combat) and are watched on live.

## Open questions
- (none: the open measurements moved to the live validation of 078)
