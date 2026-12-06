# 083 Challenges in-game validation and release gate: spec

- Status: done
- Created: 2026-12-06
- Target version: 1.3.0 (the release that ships feature 078)
- Owner: claude (build), user (in-game steps)
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | validates [078](../078-world-event-challenges-weekly-tasks-and-active-challenge/spec.md) | needs [080](../080-challenge-probe-evaluation-and-cleanup/spec.md)

## Goal
Prove in the game that feature 078 (challenges) works, step by step with dev-only helpers that record each result to
disk, and block the release until that proof (and the 080 cleanup) is done.

## Why (from the user)
"validate that everything is working - with the known dev helper etc - the version will only be released after
implementing the validation feature".

## Requirements
- R1: Dev-only commands `/ggd ch ...` in a new `UI/ChallengeDev.lua`, next to `UI/DevProbe.lua` and following its
  pattern (dev build only, plain English, not localized, kept, not throwaway). The live build has no `ch` command.
- R2: `/ggd ch state` prints in chat: the week key and time left; each task with progress / target or best and done;
  the active id and my run (none / running with time left and score / done with score); this week's paid marks;
  whether my record holds my local progress (`Challenges.Behind`); the three toggles; what the client says right now
  (grouped, in combat, on foot, position readable).
- R3: `/ggd ch week [weekKey | +n]` prints a week's task set and active run without touching any state (default: next
  week), so the tester knows when a task (e.g. the spider/scorpid one) comes up.
- R4: `/ggd ch reset week` clears this week's progress, done marks, talked NPCs and this week's paid marks;
  `/ggd ch reset run` deletes this week's run. Both work on the dev SavedVariables only (the dev build has its own
  database) and republish my record. They let goal completion, the chat line and the run be tested more than once.
- R5: `/ggd ch run short <seconds>` makes the next runs this session last `<seconds>` (10-300) instead of the entry's
  duration (memory only, gone after /reload; `/ggd ch run short` alone restores it). Dev build only.
- R6: `/ggd ch peer <taskID | run>` lets a simulated member (memory only, `Games.simulated`, never stored or sent)
  complete a task of this week or finish this week's run with a score. In the dev build the tracker's peer check also
  reads the simulated members, so the banner comes through the real path (`PeerCompletions` -> `CHALLENGE_PEER` ->
  banner queue), including the 120 s quiet window after login (the command says when it is still quiet).
- R7: `/ggd ch pay` runs the payout at once (the real rules: only ended weeks after the pay delay) and prints every
  settled challenge, or "nothing to settle".
- R8: Validation record: `/ggd ch v` lists the validation steps (V1..V16 below) with their recorded result;
  `/ggd ch v <step> ok|fail [note]` records the verdict with the time and a snapshot of the state from R2 into the
  dev database (`db.challengeValidation.steps[step]`). I read that file from disk to fill verify.md (IN-GAME rows,
  evidence = the SavedVariables file). The note is the user's text; it is stored, never sent.
- R9: Release gate (offline test `tests/test_release_gate.lua`): when `GuildGames.toc` `## Version:` is newer than the
  last release without challenges (1.2.1), the test fails unless this feature's spec says `Status: done` and
  `UI/ChallengeProbe.lua` is gone (and not in the TOC). So a release build of 1.3.0 cannot pass the suite before the
  validation is finished.
- R10: Feature 078's verify.md rows move to IN-GAME / MULTI-CLIENT from the recorded steps; 078 and 083 become `done`
  only when every step is `ok` or the user accepts it in writing (verify.md "Accepted gaps").

### Validation steps (the checklist R8 knows; dev copy, `/console scriptErrors 1`)
| Step | What to do | Expected |
|---|---|---|
| V1 | `/reload`, `/ggd` > Challenges | no Lua error; 7 icons; balance in the bottom bar, wallet opens on click; 4 tasks, time left, run card |
| V2 | solo: kill enemies matching a task of the week (`/ggd ch state` before/after) | the task counts up |
| V3 | in a group (party or follower dungeon), kill enemies | nothing counts; after leaving no catch-up |
| V4 | talk to a gossip NPC, a quest giver, a vendor, a trainer, then the vendor again | +1 each, the vendor again 0 |
| V5 | walk about 100 yd; then ride, take a taxi, use a portal / hearthstone | about +100 walking; mount/taxi/portal add 0 |
| V6 | pull 3+ enemies and kill them with AoE | multikill best >= 2 (with 080 E1 data) |
| V7 | `/ggd ch run short 60`, Start | "3, 2, 1, Go!", HUD with timer and score, kills count, run ends at 0:00, card shows the score |
| V8 | `/ggd ch reset run`, Start, `/reload` at half time | HUD comes back, run keeps counting, ends once |
| V9 | `/ggd ch reset run`, Start, accept a group invite | run ends at once with the score so far; a Start while grouped is refused |
| V10 | options: turn the guild chat line on (default off: first check that nothing is posted), `/ggd ch reset week`, complete a goal task out of combat (one in combat too) | one guild chat line each, the combat one after combat; banner + sound on my screen; no blocked-action dialog |
| V11 | wait 2 min after login, `/ggd ch peer <taskID>` and `/ggd ch peer run` | banner with sound; 10+ peers queue with "+N more" |
| V12 | options: chat, banner, sound off; repeat V10/V11; `/reload` | nothing posted/shown/played; toggles stay off |
| V13 | second member (live or dev) on the same version | their progress in the overlay and run ranking, my progress on their side |
| V14 | after the week ended (from Monday 00:10 UTC): `/ggd ch pay` | best-of, goal (past the target) and run podiums paid once, ledger lines, a second `/ggd ch pay` pays nothing |
| V15 | deDE client in a week with the spider/scorpid task (2026-W50) | a spider kill counts |
| V16 | in a week with a multikill task (or the multikill run): kill one enemy, then several fast | "Multikill x1 (best n)" with a bar draining over the window; each kill inside it raises the count and refills the bar; when the window runs out it fades out over about 2.5 s (a kill during the fade starts a new one at full strength) |

## Non-goals
- No new player-facing behaviour; the live build gains nothing but the gate test.
- No fake clock: week end and payout are validated at the real week end (V14).
- Not the 080 probe evaluation itself (080 does that; this feature only requires it done).

## Design
- Files touched:
  - `UI/ChallengeDev.lua` (new, TOC after `UI\DevProbe.lua`): the `/ggd ch` commands (R1-R8), dev build only.
  - `Core/Data/Challenges.lua` (changed): `Challenges.devRunSeconds` (nil = the entry's duration) read by `Start`;
    `Challenges.ResetWeek(weekKey)`, `Challenges.ResetRun(weekKey)` (pure, used only by the dev commands);
    `Challenges.StateLines(now, records, myName)` -> plain text lines for R2 and the R8 snapshot (pure, testable).
  - `Core/Game/ChallengeTracker.lua` (changed): the peer source is `Games.StoredRecords()` plus `Games.simulated` in
    the dev build (R6).
  - `tests/test_challenge_dev.lua` (new): R2-R8 on stubbed client; `tests/test_release_gate.lua` (new): R9.
- Data shape change: dev database only, `db.challengeValidation = { steps = { [step] = { result = "ok"|"fail",
  at = serverTime, note = string <= 200 bytes, state = string[] } } }`. Live database: none.
- Message shape change: none.
- Pure logic in `Core/Data/Challenges.lua`; WoW calls only through `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): pure helpers (`devRunSeconds`, `ResetWeek`, `ResetRun`, `StateLines`). Verify: `tests/test_challenge_dev.lua`.
- [x] T2 (M): `UI/ChallengeDev.lua` commands state/week/reset/run short/peer/pay/v, tracker peer source in dev. Verify: tests; live identity has no `ch` command (test_load).
- [x] T3 (S): release gate test. Verify: the test fails with a 1.3.0 TOC and passes with 1.2.1 (both cases in the test).
- [x] T4 (S): deploy the dev copy, hand the user the V1-V15 steps. Verify: deploy output.
- [x] T5 (M): read `GuildGames-Dev.lua` (`challengeValidation`) after each session, fill 078 verify.md and this verify.md; open a bug (bug-workflow) for every `fail`. Verify: verify.md rows with the file as evidence.
- [x] T6 (S): when all steps are ok/accepted and 080 is done: status done for 078/080/083, the gate test passes, then the release skill. Verify: suite green with the bumped TOC.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a dev command in the live build -> it must not exist (`/gg ch` unknown), and simulated peers never enter the live peer check. Pinned by: T2.
2. RF2: `reset week` after a payout -> the week can be paid again in the dev db only; never in the live db (the command does not exist there). Pinned by: T1, T2.
3. RF3: `run short` left on -> gone after /reload; never stored. Pinned by: T1.
4. RF4: a note with `|` codes or 1 kB of text -> stored escaped/truncated at 200 bytes, printed safely. Pinned by: T2.
5. RF5: the gate reads a TOC with CRLF or a missing Version line -> fails loudly, never passes by accident. Pinned by: T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (dev helpers are local; simulated members are never sent).
- [x] Stored data: `Store.SCHEMA` unchanged; `challengeValidation` exists only in the dev database, sanitized on use.
- [x] Trust model: no peer input; the note is the local user's text, escaped when printed.
- [x] Localization: dev-only plain English (like DevProbe); nothing new in the live UI.
- [x] Load order: `UI\ChallengeDev.lua` after `UI\DevProbe.lua` (needs `addon.SlashCommands`, tracker, view).
- [x] Packaging: ships like DevProbe (the file returns early outside the dev build); `features/` stays out of the zip.
- [x] Tests: `tests/test_challenge_dev.lua`, `tests/test_release_gate.lua`.
- [x] Docs: README "Development" line for `/ggd ch`, CHANGELOG (developer note), doc.md, 078 verify.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-06 User: the version with challenges is released only after this validation feature is implemented (R9 gate).
- 2026-12-06 Claude: helpers are kept (dev-only like DevProbe), unlike the throwaway 080 probe; no fake clock (V14 at the real week end).
- 2026-12-06 Claude: results are recorded in the dev SavedVariables by the user's verdict command, so I read them from disk instead of from chat.
- 2026-12-06 User: "looks good and seem to work as expected - cleanup helper commit release push - we will use the live
  version and data now to further validate". Released as 1.3.0 with the remaining steps accepted (verify.md "Accepted
  gaps"); the steps go on with the live version and its data.

## Open questions
- (none: V3, V9, V13, V14, V15 continue on the live version)
