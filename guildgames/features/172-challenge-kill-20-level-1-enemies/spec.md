# 172 Back to the cradle: kill 20 level 1 enemies: spec

- Status: verifying
- Created: 2026-12-16
- Target version: not scheduled; ships with the other challenge features on a Monday (umbrella [149](../149-ten-more-weekly-challenges/spec.md))
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A weekly goal task that pays for 20 kills of enemies that are exactly level 1.

## The entry (C11 in 149)
```lua
{ id = "lvl1kill20", metric = "kills", kind = "goal", target = 20, maximum = KILLS_MAXIMUM, reward = 30 * COIN, rewards = BEST_REWARDS, filter = { level = 1 }, from = Challenges.UNSCHEDULED, name = Text["Kill 20 level 1 enemies"], description = Text["Back to the cradle: level 1 enemies that fought you."] }
```
deDE: "Besiege 20 Gegner der Stufe 1" / "Zurück zur Wiege: Gegner der Stufe 1, die gegen dich gekämpft haben."

## Requirements
- R1: Kill filter `level = N`: counts when the enemy level (as read when it fought me) is exactly N and not hidden; an unknown or hidden level never counts.
- R2: Critters count only if a critter kill reaches the kill list (probe P5); the description follows the probe result.
- R3: Reaching 20 pays 30 AzeCoin once; no spellbook.
- R4: The entry `lvl1kill20` is appended at the end of its pool with a start week (149 T1), passes "pools are valid", and its EN/DE text fits the task row.

## Non-goals
- Changing any existing challenge, the podium amounts or the rotation rule.

## Depends on
- 164 level details; 149 probe P5 decides the wording
- 149 T1 (start week on pool entries), so the entry can be merged before its release Monday.
- Probe P5 (does a level 1 critter / level 1 enemy kill reach `ENEMY_KILLED`), run in 149 before this feature is built.

## Design
- Needs the level in kill details from 164 (`Catcher.foughtLevel`, `ENEMY_KILLED` extra args); if 172 is built first, it builds that part and 164 reuses it.
- `Core/Data/Challenges.lua`: `Matches` checks `filter.level`; entry `lvl1kill20`.
- Data shape change: none.
- Message shape change: none.
- Pure logic lives in `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `level` filter (after 164's level details). Verify: test_challenges "level 1 kills only"
- [ ] T2 (S): entry `lvl1kill20` (with start week, see 149) + deDE (wording per P5) + rotation lists + CHANGELOG + simulator shot. Verify: suite green
- [ ] T3 (S): in-game: kill a level 1 enemy and (per P5) a critter. Verify: 1/20 (2/20 if critters count)

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a critter I hit never reaches "fought me" -> no count; the description then says "enemies" and the doc names the starting zones. Pinned by: 149 probe P5
2. RF2: a high-level character kills level 1 enemies in one hit -> probe P5 checks they still reach the kill list. Pinned by: 149 probe
3. RF3: the name is long -> simulator shot, shortened if it does not fit. Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged; a record carries a value per task id, older peers skip the unknown id (`SanitizeSection`).
- [x] Stored data: none.
- [x] Trust model: a peer value above the entry's `maximum` is dropped; no peer strings are shown.
- [x] Localization: only the id is stored/sent; name and description through `Text[...]`, deDE in `Locales/deDE.lua`.
- [x] Load order: no new file.
- [x] Packaging: n/a, no new file; the probe lives in 149.
- [ ] UI layout: the task row keeps its 290 px (name 190, reward 90); simulator shot of the name and progress text.
- [x] 3D models: n/a.
- [ ] Tests: test_challenges (level 1 counts; level 2, hidden and unknown do not).
- [ ] Docs: CHANGELOG line (with the weeks whose set moved), README challenge list, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: target, reward and book as in the entry above (149 table approved).
- 2026-12-16: user: one plan per challenge; plan only, no code until asked.
- 2026-12-16: user: names short enough for the 190 px name box (detail goes into the description); 147's shrink-then-"..." stays only as a safety net.
- 2026-12-16: user: no minimum character level; a new character may finish it (paid per character, accepted).

- 2026-12-16: build before probe P5 (user: "continue with the next 3 features" with the probe question open): the
  wording stays "enemies that fought you", which is true whatever P5 shows; if P5 shows that critters count, the
  doc says so, the description does not need to change. Level details from 164 (`Catcher.foughtLevel`) are reused.
- 2026-12-16: T2 split: entry, deDE and CHANGELOG now; rotation lists and the simulator shot with 149 T12.

## Open questions
- none
