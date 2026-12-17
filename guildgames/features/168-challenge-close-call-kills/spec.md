# 168 Close call: 5 kills under 25% health: spec

- Status: verifying
- Created: 2026-12-16
- Target version: not scheduled; ships with the other challenge features on a Monday (umbrella [149](../149-ten-more-weekly-challenges/spec.md))
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A weekly goal task that pays for 5 kills made while the player's own health was below 25%.

## The entry (C7 in 149)
```lua
{ id = "closecall5", metric = "kills", kind = "goal", target = 5, maximum = KILLS_MAXIMUM, reward = 50 * COIN, book = "rare", rewards = BEST_REWARDS, filter = { lowHealth = 25 }, name = Text["Close call: 5 kills"], description = Text["Kill an enemy that fought you while your health is below 25%."] }
```
deDE: "Knapp: 5 Siege" / "Besiege einen Gegner, der gegen dich gekämpft hat, während deine Gesundheit unter 25% ist."

## Requirements
- R1: Kill details carry my health percent at the moment the kill is noted (`Api.HealthPercent("player")`, nil when secret or missing).
- R2: Kill filter `lowHealth = N`: counts when my health percent is below N and above 0 (dead counts nothing); nil never counts.
- R3: Reaching 5 pays 50 AzeCoin and a rare spellbook once.
- R4: The entry `closecall5` is appended at the end of its pool with a start week (149 T1), passes "pools are valid", and its EN/DE text fits the task row.

## Non-goals
- Changing any existing challenge, the podium amounts or the rotation rule.

## Depends on
- 149 probe P2 must pass; drop this feature if it fails
- 149 T1 (start week on pool entries), so the entry can be merged before its release Monday.
- Probe P2 (is `UnitHealth("player")` readable in combat), run in 149 before this feature is built.

## Design
- `Core/Game/Api.lua`: `Api.HealthPercent(unit)` (UnitHealth / UnitHealthMax through `NotSecret`, nil when either is hidden or the maximum is 0).
- `Core/Game/ChallengeTracker.lua`: `OnKill` adds `healthPct`.
- `Core/Data/Challenges.lua`: `Matches` checks `filter.lowHealth`.
- Data shape change: none.
- Message shape change: none.
- Pure logic lives in `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `Api.HealthPercent`. Verify: test_load "challenge reads ... survive secrets and missing functions" (health part)
- [x] T2 (S): `healthPct` in kill details, `lowHealth` filter. Verify: test_challenges "close call counts below 25% only"
- [x] T3 (S): entry `closecall5` (with start week, see 149) + deDE + rotation lists + CHANGELOG + simulator shot. Verify: suite green
  (done except the rotation lists and the simulator shot, with 149 T12; `from = Challenges.UNSCHEDULED` until then)
- [ ] T4 (S): in-game: kill at low health and at full health. Verify: 1/5, then no change

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the kill is noted a moment after the death (threat list / nameplate update) and a heal landed in between -> my health then counts; accepted, written in doc.md limits. Pinned by: T2
2. RF2: health is secret in combat on this client -> the whole feature is dropped (probe P2). Pinned by: 149 probe
3. RF3: a killing blow by a DoT while I am already dead -> 0% never counts. Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged; a record carries a value per task id, older peers skip the unknown id (`SanitizeSection`).
- [x] Stored data: none.
- [x] Trust model: a peer value above the entry's `maximum` is dropped; no peer strings are shown.
- [x] Localization: only the id is stored/sent; name and description through `Text[...]`, deDE in `Locales/deDE.lua`.
- [x] Load order: no new file.
- [x] Packaging: n/a, no new file; the probe lives in 149.
- [ ] UI layout: the task row keeps its 290 px (name 190, reward 90); simulator shot of the name and progress text.
- [x] 3D models: n/a.
- [x] Tests: test_load (health secret/nil/missing/max 0), test_challenges (20% counts; 25%, 30%, 0 and nil do not).
- [x] Docs: CHANGELOG line (with the weeks whose set moved), README challenge list, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: target, reward and book as in the entry above (149 table approved).
- 2026-12-16: user: one plan per challenge; plan only, no code until asked.
- 2026-12-16: user: names short enough for the 190 px name box (detail goes into the description); 147's shrink-then-"..." stays only as a safety net.
- 2026-12-16: built before probe P2 on `UnitHealth`/`UnitHealthMax` (user: "continue with the next task"; validation at the
  end of the chain). A hidden health counts nothing, so a failed P2 makes the task never count; it is then dropped before T12.

## Open questions
- none
