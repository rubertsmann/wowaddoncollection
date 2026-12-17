# 167 Catch 20 fish: spec

- Status: verifying
- Created: 2026-12-16
- Target version: not scheduled; ships with the other challenge features on a Monday (umbrella [149](../149-ten-more-weekly-challenges/spec.md))
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A weekly goal task that pays for 20 catches with fishing.

## The entry (C6 in 149)
```lua
{ id = "fish20", metric = "fish", kind = "goal", target = 20, maximum = 2000, reward = 40 * COIN, rewards = BEST_REWARDS, name = Text["Catch 20 fish"], description = Text["Each fishing catch you loot."], from = Challenges.UNSCHEDULED }
```
deDE: "Fange 20 Fische" / "Jeder Fang beim Angeln, den du plünderst."

## Requirements
- R1: A loot window that the client marks as fishing loot (`IsFishingLoot()` true at `LOOT_OPENED`) counts +1; at most one count per 3 seconds.
- R2: Corpse, chest and herb loot count nothing; a missing or secret `IsFishingLoot` counts nothing and never raises.
- R3: Reaching 20 pays 40 AzeCoin once.
- R4: The entry `fish20` is appended at the end of its pool with a start week (149 T1), passes "pools are valid", and its EN/DE text fits the task row.

## Non-goals
- Changing any existing challenge, the podium amounts or the rotation rule.

## Depends on
- 149 probe P1 must pass; drop this feature if it fails
- 149 T1 (start week on pool entries), so the entry can be merged before its release Monday.
- Probe P1 (does `IsFishingLoot()` exist and tell a fishing window from a corpse, also with auto-loot), run in 149 before this feature is built.

## Design
- `Core/Game/Api.lua`: `Api.IsFishingLoot()` through `flag()` (false when missing).
- `Core/Data/Challenges.lua`: `METRICS.fish`, `FISH_GAP = 3`; `scopeStep` keeps the clock of the last counted catch
  per scope in `session.lastFish` (cleared with the run and the week reset).
- `Core/Game/ChallengeTracker.lua`: `LOOT_OPENED` -> `Tracker.OnLoot()`.
- Data shape change: none (task value only).
- Message shape change: none.
- Pure logic lives in `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `Api.IsFishingLoot`. Verify: test_load "fishing loot flag is secret-safe"
- [x] T2 (S): `fish` metric with the 3 s gap. Verify: test_challenges "two loot windows of one catch count once"
- [x] T3 (S): `LOOT_OPENED` handler. Verify: test_challenge_tracker "a fishing loot window counts a fish"
- [ ] T4 (S): entry `fish20` (with start week, see 149) + deDE + rotation lists + CHANGELOG. Verify: suite green
  (done except the rotation lists and the simulator shot, which come with 149 T12)
- [ ] T5 (S): in-game: fish 2 catches, loot a corpse. Verify: 2/20

## Review Focus (failure modes a happy-path test would miss)
1. RF1: auto-loot closes the window at once -> `LOOT_OPENED` still fires and counts (probe P1 checks). Pinned by: 149 probe
2. RF2: a fishing catch that is junk or empty -> counts (it was a catch). Pinned by: T3
3. RF3: fishing in a group -> nothing (the solo gate). Pinned by: T3

## Cross-cutting checklist
- [x] Protocol: unchanged; a record carries a value per task id, older peers skip the unknown id (`SanitizeSection`).
- [x] Stored data: none (task value only).
- [x] Trust model: a peer value above the entry's `maximum` is dropped; no peer strings are shown.
- [x] Localization: only the id is stored/sent; name and description through `Text[...]`, deDE in `Locales/deDE.lua`.
- [x] Load order: no new file.
- [x] Packaging: n/a, no new file; the probe lives in 149.
- [ ] UI layout: the task row keeps its 290 px (name 190, reward 90); simulator shot of the name and progress text.
- [x] 3D models: n/a.
- [x] Tests: test_load (fishing flag true/secret/nil/missing), test_challenges (gap), test_challenge_tracker (fishing loot counts, corpse loot not).
- [x] Docs: CHANGELOG line (with the weeks whose set moved), README challenge list, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: target, reward and book as in the entry above (149 table approved).
- 2026-12-16: user: one plan per challenge; plan only, no code until asked.
- 2026-12-16: built before probe P1 on the assumed `IsFishingLoot()` (user: "continue with the next task", validation
  at the end of the chain). A missing or secret answer counts nothing, so a failed P1 means the task never counts and
  is dropped before T12, never that it counts wrong loot.
- 2026-12-16: the 3 s gap counts from the last counted catch, per scope (week, run).

## Open questions
- none
