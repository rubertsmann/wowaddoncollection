# 164 Giant slayer: 5 enemies 3+ levels above you: spec

- Status: verifying
- Created: 2026-12-16
- Target version: not scheduled; ships with the other challenge features on a Monday (umbrella [149](../149-ten-more-weekly-challenges/spec.md))
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A weekly goal task that pays for 5 kills of enemies at least 3 levels above the player.

## The entry (C3 in 149)
```lua
{ id = "upkill5", metric = "kills", kind = "goal", target = 5, maximum = KILLS_MAXIMUM, reward = 60 * COIN, book = "epic", rewards = BEST_REWARDS, filter = { levelAbove = 3 }, from = Challenges.UNSCHEDULED, name = Text["Giant slayer: 5 kills"], description = Text["Enemies at least 3 levels above you that fought you. A skull (??) counts."] }
```
deDE: "Riesentöter: 5 Siege" / "Gegner, die mindestens 3 Stufen über dir sind und gegen dich gekämpft haben. Ein Totenkopf (??) zählt."

## Requirements
- R1: Kill details carry the enemy level and hidden flag (as read when it fought me) and my level at the kill.
- R2: Kill filter `levelAbove = N`: counts when enemy level - my level >= N, or when the enemy level was hidden ("??"); an unknown level never counts.
- R3: Reaching 5 pays 60 AzeCoin and an epic spellbook once.
- R4: The entry `upkill5` is appended at the end of its pool with a start week (149 T1), passes "pools are valid", and its EN/DE text fits the task row.

## Non-goals
- Changing any existing challenge, the podium amounts or the rotation rule.

## Depends on
- none; 172 builds on its level details
- 149 T1 (start week on pool entries), so the entry can be merged before its release Monday.

## Design
- `Core/Game/Catcher.lua`: a side table `Catcher.foughtLevel[guid] = { level, hidden }` filled where `Catcher.fought[guid]` is set and cleared with it (the shape of `Catcher.fought`, GUID -> npc id, stays as other code reads it); `ENEMY_KILLED` fires with the level and hidden flag as extra arguments (old listeners ignore them).
- `Core/Game/ChallengeTracker.lua`: `OnKill(npcID, clock, level, hidden)` adds `level`, `hidden`, `myLevel` to `details`.
- `Core/Data/Challenges.lua`: `Matches` checks `filter.levelAbove`; entry `upkill5`. The level details are shared with 172 (level 1 kills).
- `Core/Game/Api.lua`: my level through the existing `UnitLevel("player")` read (Api.lua:80); no second reader.
- Data shape change: none; `Catcher.fought` is session-only.
- Message shape change: none.
- Pure logic lives in `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): level and hidden kept in `Catcher.foughtLevel`, passed with `ENEMY_KILLED`. Verify: Catcher test "a kill carries the level it showed"
- [x] T2 (S): `OnKill` details with level, hidden, my level. Verify: test_challenge_tracker "a kill passes levels to the challenge"
- [x] T3 (S): `levelAbove` filter. Verify: test_challenges "level above: +3 and ?? count, +2 and unknown do not"
- [ ] T4 (S): entry `upkill5` (with start week, see 149) + deDE + rotation lists + CHANGELOG + simulator shot. Verify: suite green
- [ ] T5 (S): in-game: kill a +3 enemy and a +2 enemy. Verify: 1/5 after the first, unchanged after the second

## Review Focus (failure modes a happy-path test would miss)
1. RF1: I level up during the fight -> my level at the kill counts (read at the kill, not at the pull). Pinned by: T2
2. RF2: an enemy first seen through a nameplate with its level secret -> no level, no count, no error. Pinned by: T3
3. RF3: a world boss with "??" counts even when its real level is +2 -> accepted (the skull is the point). Pinned by: T3

## Cross-cutting checklist
- [x] Protocol: unchanged; a record carries a value per task id, older peers skip the unknown id (`SanitizeSection`).
- [x] Stored data: none; `Catcher.fought` is session-only.
- [x] Trust model: a peer value above the entry's `maximum` is dropped; no peer strings are shown.
- [x] Localization: only the id is stored/sent; name and description through `Text[...]`, deDE in `Locales/deDE.lua`.
- [x] Load order: no new file.
- [x] Packaging: n/a, no new file.
- [ ] UI layout: the task row keeps its 290 px (name 190, reward 90); simulator shot of the name and progress text.
- [x] 3D models: n/a.
- [x] Tests: test_challenges (+3 counts, +2 not, hidden counts, no level not), test_challenge_tracker (level passed through), a Catcher kill test with the level.
- [x] Docs: CHANGELOG line (no week moves while the entry is unscheduled), README challenge list, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: target, reward and book as in the entry above (149 table approved).
- 2026-12-16: user: one plan per challenge; plan only, no code until asked.
- 2026-12-16: user: names short enough for the 190 px name box (detail goes into the description); 147's shrink-then-"..." stays only as a safety net.

- 2026-12-16: build: `Catcher.foughtLevel[guid]` keeps the first known level of a fought enemy (a level hidden as a
  secret at the first sighting is taken from a later one); a "??" enemy keeps only `hidden = true`, as the snapshot's
  level for it is a placeholder (my level + 10). The table is cleared with `Catcher.fought` (kill, overflow, dev reset).
- 2026-12-16: T4 split: entry, deDE and CHANGELOG now; rotation lists and the simulator shot with 149 T12.

## Open questions
- none
