# 163 Big game: kill 15 dragonkin, giants or elementals: spec

- Status: verifying
- Created: 2026-12-16
- Target version: not scheduled; ships with the other challenge features on a Monday (umbrella [149](../149-ten-more-weekly-challenges/spec.md))
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A weekly goal task that pays for 15 kills of dragonkin, giants or elementals.

## The entry (C2 in 149)
```lua
{ id = "biggame15", metric = "kills", kind = "goal", target = 15, maximum = KILLS_MAXIMUM, reward = 50 * COIN, rewards = BEST_REWARDS, filter = { types = { 2, 4, 5 } }, from = Challenges.UNSCHEDULED, name = Text["Big game: kill 15"], description = Text["Dragonkin, giants and elementals that fought you."] }
```
deDE: "Großwild: 15 Siege" / "Drachkin, Riesen und Elementare, die gegen dich gekämpft haben."

## Requirements
- R1: A kill of a creature with type 2 (dragonkin), 4 (elemental) or 5 (giant) counts +1; any other type or an unknown type counts nothing.
- R2: Reaching 15 pays 50 AzeCoin once; no spellbook.
- R3: The entry `biggame15` is appended at the end of its pool with a start week (149 T1), passes "pools are valid", and its EN/DE text fits the task row.

## Non-goals
- Changing any existing challenge, the podium amounts or the rotation rule.

## Depends on
- none
- 149 T1 (start week on pool entries), so the entry can be merged before its release Monday.

## Design
- `Core/Data/Challenges.lua`: the entry only; the `types` filter exists (`Challenges.Matches`).
- No tracker or Api change: kill details carry `type` from the collection entry (`Tracker.OnKill`).
- Data shape change: none (task value per id only).
- Message shape change: none.
- Pure logic lives in `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): entry `biggame15` (with start week, see 149) + deDE. Verify: "pools are valid", test_store_and_locale
- [x] T2 (S): filter test for the three types. Verify: test_challenges "big game counts dragonkin, elementals and giants only"
- [ ] T3 (S): rotation lists + CHANGELOG + simulator shot (longest name of the set). Verify: suite green, shot in evidence/
- [ ] T4 (S): in-game: kill an elemental. Verify: task shows 1/15

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a creature whose type was never read (collection entry without `st.type`) -> no count, no error. Pinned by: T2
2. RF2: the name is the longest of the set and may not fit 190 px -> shortened ("Big game: dragons, giants, elementals") before release. Pinned by: T3

## Cross-cutting checklist
- [x] Protocol: unchanged; a record carries a value per task id, older peers skip the unknown id (`SanitizeSection`).
- [x] Stored data: none (task value per id only).
- [x] Trust model: a peer value above the entry's `maximum` is dropped; no peer strings are shown.
- [x] Localization: only the id is stored/sent; name and description through `Text[...]`, deDE in `Locales/deDE.lua`.
- [x] Load order: no new file.
- [x] Packaging: n/a, no new file.
- [ ] UI layout: the task row keeps its 290 px (name 190, reward 90); simulator shot of the name and progress text.
- [x] 3D models: n/a.
- [x] Tests: test_challenges: a dragonkin, an elemental and a giant count; a beast and a type-less kill do not.
- [x] Docs: CHANGELOG line (no week moves while the entry is unscheduled), README challenge list, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: target, reward and book as in the entry above (149 table approved).
- 2026-12-16: user: one plan per challenge; plan only, no code until asked.
- 2026-12-16: user: names short enough for the 190 px name box (detail goes into the description); 147's shrink-then-"..." stays only as a safety net.

- 2026-12-16: T3 split: rotation lists and the simulator shot move to 149 T12 (the release step sets one `from` for all
  built entries); the CHANGELOG line is written now. The name "Big game: kill 15" is short, so RF2 is moot.

## Open questions
- none
