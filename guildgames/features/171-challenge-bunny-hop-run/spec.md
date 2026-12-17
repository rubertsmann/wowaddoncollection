# 171 Bunny hop run: spec

- Status: verifying
- Created: 2026-12-16
- Target version: not scheduled; ships with the other challenge features on a Monday (umbrella [149](../149-ten-more-weekly-challenges/spec.md))
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A 5-minute active run: the most jumps wins, a jump counting only after 3 yards on foot since the last counted one.

## The entry (C10 in 149)
```lua
{ id = "rush_hop", metric = "jumps", kind = "run", duration = 300, maximum = 1000, rewards = RUN_REWARDS, name = Text["Bunny hop"], description = Text["Jump as often as you can in 5 minutes, moving at least 3 yards between jumps."] }
```
deDE: "Hasenhüpfer" / "Springe in 5 Minuten so oft du kannst und bewege dich zwischen den Sprüngen mindestens 3 Meter."

## Requirements
- R1: A jump (a hook on `JumpOrAscendStart`) counts +1 during my running run when I am on foot and moved at least 3 yards on foot since the last counted jump.
- R2: Jumping in place, while mounted, while swimming or outside a run counts nothing.
- R3: The yards between jumps come from the foot sampler (same rules); they are session state of the run.
- R4: The run pays the run podium (`RUN_REWARDS`) like the other runs.
- R5: The entry `rush_hop` is appended at the end of its pool with a start week (149 T1), passes "pools are valid", and its EN/DE text fits the task row.

## Non-goals
- Changing any existing challenge, the podium amounts or the rotation rule.

## Depends on
- 149 probe P4; without the hook the feature is dropped
- 149 T1 (start week on pool entries), so the entry can be merged before its release Monday.
- Probe P4 (does a hook on `JumpOrAscendStart` fire, also while moving), run in 149 before this feature is built.

## Design
- `Core/Game/Api.lua`: `Api.HookJump(callback)` (hooksecurefunc on `JumpOrAscendStart`; false when missing).
- `Core/Data/Challenges.lua`: `METRICS.jumps`; the run scope keeps `sinceJump` yards; `scopeStep` for footDistance samples also adds to it while a jumps run runs.
- `Core/Game/ChallengeTracker.lua`: the jump hook -> `Note("jumps", 1, { onFoot })`. The sampler runs on a timer, so `sinceJump` can lag by one sample; accepted, written in doc.md limits.
- Data shape change: none (the run state is already saved; `sinceJump` is session state).
- Message shape change: none.
- Pure logic lives in `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `Api.HookJump`. Verify: test_load "challenge reads ..." (hooked, missing function, refused hook)
- [x] T2 (M): `jumps` metric with the 3 yd rule in the run scope. Verify: test_challenges "a bunny hop counts a jump after 3 yards on foot, only during its run"
- [x] T3 (S): tracker hook. Verify: test_challenge_tracker "a jump during a bunny hop run counts after 3 yards on foot"
- [x] T4 (S): entry `rush_hop` in ACTIVE (with start week, see 149) + deDE + run rotation lists + CHANGELOG. Verify: suite green (rotation lists and simulator shot wait for 149 T12); dev `/ggd ch add rush_hop` makes it this week's run
- [ ] T5 (S): in-game: start the run, hop forward, jump in place. Verify: forward hops count, in-place jumps do not

## Review Focus (failure modes a happy-path test would miss)
1. RF1: holding space on the spot -> nothing. Pinned by: T2
2. RF2: the hook does not fire on this client (protected jump) -> the feature is dropped (probe P4). Pinned by: 149 probe
3. RF3: running and jumping every 2 yards -> only every second jump counts; the description says 3 yards. Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged; a record carries a value per task id, older peers skip the unknown id (`SanitizeSection`).
- [x] Stored data: none (the run state is already saved; `sinceJump` is session state).
- [x] Trust model: a peer value above the entry's `maximum` is dropped; no peer strings are shown.
- [x] Localization: only the id is stored/sent; name and description through `Text[...]`, deDE in `Locales/deDE.lua`.
- [x] Load order: no new file.
- [x] Packaging: n/a, no new file; the probe lives in 149.
- [ ] UI layout: the task row keeps its 290 px (name 190, reward 90); simulator shot of the name and progress text.
- [x] 3D models: n/a.
- [x] Tests: test_load (HookJump with and without hooksecurefunc), test_challenges (a jump after 3 yd counts, in place not, outside the run not).
- [x] Docs: CHANGELOG line (with the weeks whose set moved), README challenge list, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: target, reward and book as in the entry above (149 table approved).
- 2026-12-16: user: one plan per challenge; plan only, no code until asked.
- 2026-12-16: user: keep Bunny hop as a fun run, even though holding forward and space gives a near-maximum score.

- 2026-12-16: built before probe P4 (user: continue with the next features; validation at the end of the chain).
  A failed P4 (the hook never fires) drops `rush_hop` before 149 T12.
- 2026-12-16: `/ggd ch add <runID>` makes a run this week's run (dev database), so the run can be tried in game
  before its week (the command refused runs before).

## Open questions
- none
