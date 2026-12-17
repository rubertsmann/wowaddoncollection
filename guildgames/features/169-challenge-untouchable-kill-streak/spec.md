# 169 Untouchable: longest kill streak: spec

- Status: verifying
- Created: 2026-12-16
- Target version: not scheduled; ships with the other challenge features on a Monday (umbrella [149](../149-ten-more-weekly-challenges/spec.md))
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A weekly best-of task: the longest run of kills without dying this week wins the podium.

## The entry (C8 in 149)
```lua
{ id = "untouch", metric = "streak", kind = "best", maximum = KILLS_MAXIMUM, rewards = BEST_REWARDS, name = Text["Longest kill streak"], description = Text["Kills in a row without dying. Joining a group ends the streak."] }
```
deDE: "Längste Siegesserie" / "Siege in Folge, ohne zu sterben. Eine Gruppe beendet die Serie."

## Requirements
- R1: Every counted kill (any enemy that fought me, solo) raises the current streak by 1; the task value is the best streak of the week.
- R2: Dying (`PLAYER_DEAD`) or joining a group sets the current streak to 0; the best stays.
- R3: The current streak is saved in the week (`streakNow`), so a /reload or a logout keeps it; a new week starts at 0.
- R4: Feign death does not end the streak (probe P3).
- R5: The entry `untouch` is appended at the end of its pool with a start week (149 T1), passes "pools are valid", and its EN/DE text fits the task row.

## Non-goals
- Changing any existing challenge, the podium amounts or the rotation rule.

## Depends on
- 149 probe P3; without a death event the feature is dropped
- 149 T1 (start week on pool entries), so the entry can be merged before its release Monday.
- Probe P3 (does `PLAYER_DEAD` fire on death, and not on feign death), run in 149 before this feature is built.

## Design
- `Core/Data/Challenges.lua`: `METRICS.streak` (entry metric only, never noted on its own); week field `streakNow`; the `kills` branch of `scopeStep` raises `holder.streakNow` (week scope only) and sets `step.streak`; `nextValue` for a `streak` entry on a `kills` event = `step.streak` when above old; `Challenges.EndStreak()` sets `streakNow = 0`. One kill, one `Note` call: no second journal line or completion pass per kill.
- `Core/Game/ChallengeTracker.lua`: `OnKill` unchanged; `PLAYER_DEAD` -> `EndStreak`; `OnGroupChanged` -> `EndStreak`.
- Data shape change: additive `streakNow` per week, sanitized (integer 0..KILLS_MAXIMUM); no `Store.SCHEMA` bump.
- Message shape change: none.
- Pure logic lives in `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): `streak` metric, `streakNow`, `EndStreak`. Verify: test_challenges "the kill streak grows per kill, a death or group ends it, ...", "a kill streak over Monday ..."
- [x] T2 (S): tracker: kill, death and group hooks. Verify: test_challenge_tracker "dying or joining a group ends the kill streak"
- [x] T3 (S): entry `untouch` (with start week, see 149) + deDE + rotation lists + CHANGELOG. Verify: suite green (rotation lists and simulator shot wait for 149 T12)
- [ ] T4 (S): in-game: 3 kills, /reload, 1 kill, die, 1 kill. Verify: value 4, current 1

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a /reload in the middle of a streak -> continues. Pinned by: T1
2. RF2: a grouped kill -> not counted (solo gate), and joining the group already ended the streak. Pinned by: T2
3. RF3: a hunter's feign death fires `PLAYER_DEAD`? -> probe P3 decides; if it does, the doc says so. Pinned by: 149 probe
4. RF4: a streak running over Monday -> the new week starts at 0, the old week's best is final. Pinned by: T1

## Cross-cutting checklist
- [x] Protocol: unchanged; a record carries a value per task id, older peers skip the unknown id (`SanitizeSection`).
- [x] Stored data: additive `streakNow` per week, sanitized (integer 0..KILLS_MAXIMUM); no `Store.SCHEMA` bump.
- [x] Trust model: a peer value above the entry's `maximum` is dropped; no peer strings are shown.
- [x] Localization: only the id is stored/sent; name and description through `Text[...]`, deDE in `Locales/deDE.lua`.
- [x] Load order: no new file.
- [x] Packaging: n/a, no new file; the probe lives in 149.
- [ ] UI layout: the task row keeps its 290 px (name 190, reward 90); simulator shot of the name and progress text.
- [x] 3D models: n/a.
- [x] Tests: test_challenges (streak grows, death resets, best kept, reload keeps current, new week 0), test_challenge_tracker (PLAYER_DEAD, group join).
- [x] Docs: CHANGELOG line (with the weeks whose set moved), README challenge list, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: target, reward and book as in the entry above (149 table approved).
- 2026-12-16: user: one plan per challenge; plan only, no code until asked.
- 2026-12-16: user: names short enough for the 190 px name box (detail goes into the description); 147's shrink-then-"..." stays only as a safety net.

- 2026-12-16: built before probe P3 (user: continue with the next features; validation at the end of the chain).
  A failed P3 (no `PLAYER_DEAD`, or it fires on feign death) changes the doc or drops `untouch` before 149 T12.

## Open questions
- none
