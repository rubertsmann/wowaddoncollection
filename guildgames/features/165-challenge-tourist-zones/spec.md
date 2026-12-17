# 165 Tourist: walk in 6 zones: spec

- Status: verifying
- Created: 2026-12-16
- Target version: not scheduled; ships with the other challenge features on a Monday (umbrella [149](../149-ten-more-weekly-challenges/spec.md))
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A weekly goal task that pays when the player has walked at least 100 yards on foot in each of 6 different zones this week.

## The entry (C4 in 149)
```lua
{ id = "zones6", metric = "zones", kind = "goal", target = 6, maximum = Challenges.MAXIMUM_ZONES, reward = 40 * COIN, book = "rare", rewards = BEST_REWARDS, from = Challenges.UNSCHEDULED, name = Text["Tourist: walk in 6 zones"], description = Text["Walk 100 yards on foot in each zone. Flying and taxis do not count."] }
```
deDE: "Tourist: 6 Gebiete" / "Laufe in jedem Gebiet 100 Meter zu Fuß. Fliegen und Flugrouten zählen nicht."

## Requirements
- R1: The foot sampler's yards are also summed per zone, the zone being `Api.PlayerMapID()` (C_Map.GetBestMapForUnit) at the sample; a zone counts +1 the moment its sum reaches 100. (The `map` of `Api.PlayerPosition` is the continent/instance id from UnitPosition, not a zone: not usable here.)
- R2: Only on-foot yards count (taxi, flying, mounted and swimming give none; the sampler's rules hold: >15 yd per sample dropped, nothing right after a loading screen).
- R3: The per-map sums are per week, saved and sanitized (at most 200 maps, each capped at 100); a /reload keeps them.
- R4: Reaching 6 pays 40 AzeCoin and a rare spellbook once.
- R5: The entry `zones6` is appended at the end of its pool with a start week (149 T1), passes "pools are valid", and its EN/DE text fits the task row.

## Non-goals
- Changing any existing challenge, the podium amounts or the rotation rule.

## Depends on
- none
- 149 T1 (start week on pool entries), so the entry can be merged before its release Monday.

## Design
- `Core/Data/Challenges.lua`: `METRICS.zones`; week field `zoneYards = { [mapID] = yards }`; `scopeStep` for `zones` adds yards to the map and sets `step.newZone`; `nextValue` +1 on it.
- `Core/Game/ChallengeTracker.lua`: `Sample` also reads `Api.PlayerMapID()` and notes `zones` with `{ zone = uiMapID }` when yards > 0 (same call site as `footDistance`; the sampler's continuity check keeps using the continent id).
- Zone granularity: the best uiMap for the player (a zone; a capital city is its own uiMap, micro maps such as a cave can be their own uiMap too). Sub-zone names do not count separately.
- Data shape change: additive `zoneYards` per week, sanitized (integer map ids, yards 0-100, at most 200 entries); no `Store.SCHEMA` bump.
- Message shape change: none.
- Pure logic lives in `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): `zones` metric, `zoneYards` in the week. Verify: test_challenges "a zone counts once at 100 yards"
- [x] T2 (S): `Sample` feeds zones. Verify: test_challenge_tracker "walking in a map counts its yards"
- [ ] T3 (S): entry `zones6` (with start week, see 149) + deDE + rotation lists + CHANGELOG + simulator shot. Verify: suite green
- [ ] T4 (S): in-game: walk 100 yards in one zone, cross into another. Verify: 1/6, then 2/6 after 100 more yards

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a flight path over 6 zones -> no zone (not on foot). Pinned by: T1
2. RF2: walking along a zone border, 60 + 60 yards in two maps -> neither counts yet. Pinned by: T1
3. RF3: a sample with no map (inside an instance) -> no yards for any zone, no error. Pinned by: T2
4. RF4: `GetBestMapForUnit` gives a micro map (a cave, a building floor) inside a zone -> it counts as its own zone; accepted unless the in-game check shows it is easy to farm (then map it to its parent with `C_Map.GetMapInfo(id).parentMapID`). Pinned by: T4

## Cross-cutting checklist
- [x] Protocol: unchanged; a record carries a value per task id, older peers skip the unknown id (`SanitizeSection`).
- [x] Stored data: additive `zoneYards` per week, sanitized (integer map ids, yards 0-100, at most 200 entries); no `Store.SCHEMA` bump.
- [x] Trust model: a peer value above the entry's `maximum` is dropped; no peer strings are shown.
- [x] Localization: only the id is stored/sent; name and description through `Text[...]`, deDE in `Locales/deDE.lua`.
- [x] Load order: no new file.
- [x] Packaging: n/a, no new file.
- [ ] UI layout: the task row keeps its 290 px (name 190, reward 90); simulator shot of the name and progress text.
- [x] 3D models: n/a.
- [x] Tests: test_challenges (100 yd counts once, 99 not, a second map, cap, garbage sanitized), test_challenge_tracker (a sample feeds zones).
- [x] Docs: CHANGELOG line (no week moves while the entry is unscheduled), README challenge list, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: target, reward and book as in the entry above (149 table approved).
- 2026-12-16: user: one plan per challenge; plan only, no code until asked.
- 2026-12-16: user: names short enough for the 190 px name box (detail goes into the description); 147's shrink-then-"..." stays only as a safety net.

- 2026-12-16: build: constants `Challenges.MAXIMUM_ZONES` (200), `ZONE_YARDS` (100), `MAXIMUM_MAP_ID` (100000, the
  sanitizer's bound for a uiMapID); yards are kept as numbers (not floored) so short samples add up. A map new after
  the 200-map cap is not counted; a known map still adds up. `ResetWeek` (dev) clears `zoneYards`.
- 2026-12-16: T3 split: entry, deDE and CHANGELOG now; rotation lists and the simulator shot with 149 T12.

## Open questions
- none
