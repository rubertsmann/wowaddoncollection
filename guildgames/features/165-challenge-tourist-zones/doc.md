# Challenge tourist zones

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A weekly goal task, **Tourist: walk in 6 zones**: walk at least 100 yards on foot in each of 6 different zones this
week. Flying, taxis, mounts and swimming give no yards. At 6 it pays 40 AzeCoin and the week's rare spellbook once,
then keeps counting zones for the top 3. Only while you are not in a group.

## How to use
- UI: the task row on the Challenges panel in the week it is in the rotation.
- Dev: `/ggd ch add zones6` puts it into this week (dev database).

## How it works
- `Core/Game/ChallengeTracker.lua`: `Tracker.Sample` (every 0.5 s) notes `zones` with the sample's on-foot yards and
  `{ zone = Api.PlayerMapID() }` (C_Map.GetBestMapForUnit) whenever the foot sampler gives yards.
- `Core/Data/Challenges.lua`: metric `zones`; week field `zoneYards = { [uiMapID] = yards }` (capped at
  `ZONE_YARDS` = 100, at most `MAXIMUM_ZONES` = 200 maps); a map counts +1 when it reaches 100 (`scopeStep` ->
  `step.newZone`, `nextValue`). Entry `zones6` at the end of WEEKLY, `from = Challenges.UNSCHEDULED` until 149 T12.
- Data (SavedVariables): additive `zoneYards` per week, sanitized (integer map ids 1-100000, yards 0-100, at most
  200) and repaired when missing; no `Store.SCHEMA` bump. Not sent to peers.
- Messages: no change (the record carries `zones6 = value`).

## Localization
deDE "Tourist: 6 Gebiete" / "Laufe in jedem Gebiet 100 Meter zu Fuß. Fliegen und Flugrouten zählen nicht."

## Limits and known issues
- Not in any week until 149 T12 sets its release Monday.
- A zone is the client's best map for the player: a capital city is its own map, and so may be a cave or a building
  floor (open: in-game check whether that is easy to farm).
- Yards count from the second sample after a loading screen or a mount; samples over 15 yards are dropped.

## Changelog line
- New: weekly task **Tourist: walk in 6 zones** (100 yards on foot in each): 40 AzeCoin and a rare spellbook.
