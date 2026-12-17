# 166 Swim 500 yards: spec

- Status: verifying
- Created: 2026-12-16
- Target version: not scheduled; ships with the other challenge features on a Monday (umbrella [149](../149-ten-more-weekly-challenges/spec.md))
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A weekly goal task that pays when the player has swum 500 yards this week.

## The entry (C5 in 149)
```lua
{ id = "swim500", metric = "swimDistance", kind = "goal", target = 500, maximum = FOOT_MAXIMUM, reward = 30 * COIN, rewards = BEST_REWARDS, from = Challenges.UNSCHEDULED, name = Text["Swim 500 yards"], description = Text["Yards swimming: not mounted, not dead."] }
```
deDE: "Schwimme 500 Meter" / "Meter beim Schwimmen: nicht beritten, nicht tot."

## Requirements
- R1: `Api.MovementState()` tells `swimming` (swimming, not mounted, not dead/ghost) next to `onFoot`; an unreadable flag is no swimming.
- R2: Swim samples count with the foot sampler's rules (>15 yd per sample dropped, nothing right after a loading screen) in their own carry, so walking and swimming never mix.
- R3: Reaching 500 pays 30 AzeCoin once.
- R4: The entry `swim500` is appended at the end of its pool with a start week (149 T1), passes "pools are valid", and its EN/DE text fits the task row.

## Non-goals
- Changing any existing challenge, the podium amounts or the rotation rule.

## Depends on
- none
- 149 T1 (start week on pool entries), so the entry can be merged before its release Monday.

## Design
- `Core/Game/Api.lua`: `MovementState` returns `{ onFoot, swimming }`.
- `Core/Data/Challenges.lua`: `METRICS.swimDistance`; a second sampler state (`Tracker.swim`) through the same `Challenges.FootStep` (`onFoot = swimming`); carry per metric (`<scope>:swim`).
- `Core/Game/ChallengeTracker.lua`: `Sample` runs the swim sampler and notes `swimDistance`.
- Data shape change: none (task value only; samplers are session state).
- Message shape change: none.
- Pure logic lives in `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `swimming` in `MovementState`. Verify: test_load "movement state tells swimming"
- [x] T2 (M): swim sampler and `swimDistance`. Verify: test_challenges "swimming counts its own yards"
- [ ] T3 (S): entry `swim500` (with start week, see 149) + deDE + rotation lists + CHANGELOG. Verify: suite green
- [ ] T4 (S): in-game: swim across a lake. Verify: progress grows while swimming, not while walking on the shore

## Review Focus (failure modes a happy-path test would miss)
1. RF1: swimming in place against a wall (position does not change) -> no yards. Pinned by: T2
2. RF2: water walking / levitating over water (not swimming) -> no swim yards. Pinned by: T1 (flag false)
3. RF3: a teleport while swimming -> the jump is dropped. Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged; a record carries a value per task id, older peers skip the unknown id (`SanitizeSection`).
- [x] Stored data: none (task value only; samplers are session state).
- [x] Trust model: a peer value above the entry's `maximum` is dropped; no peer strings are shown.
- [x] Localization: only the id is stored/sent; name and description through `Text[...]`, deDE in `Locales/deDE.lua`.
- [x] Load order: no new file.
- [x] Packaging: n/a, no new file.
- [ ] UI layout: the task row keeps its 290 px (name 190, reward 90); simulator shot of the name and progress text.
- [x] 3D models: n/a.
- [ ] Tests: test_load (swimming flag: true, secret, nil, missing), test_challenges (swim samples count, walking samples not, a 20 yd jump dropped), test_challenge_tracker.
- [ ] Docs: CHANGELOG line (with the weeks whose set moved), README challenge list, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: target, reward and book as in the entry above (149 table approved).
- 2026-12-16: user: one plan per challenge; plan only, no code until asked.

- 2026-12-16: build: `Challenges.FootStep` is reused as it is: the swim sampler passes `onFoot = swimming` (no second
  flag name); its carry is `session.carry["<scope>:swim"]`, so walking and swimming never share a fraction.
  `MovementState` checks the other blockers first, then `swimming = IsSwimming() == true`, `onFoot = IsSwimming() ==
  false` (a secret: neither). The step that enters the water counts like the step off a mount counts on foot.
- 2026-12-16: T3 split: entry, deDE and CHANGELOG now; rotation lists and the simulator shot with 149 T12.

## Open questions
- none
