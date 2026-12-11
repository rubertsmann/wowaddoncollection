# 113 Sleeping bed trinket: spec

- Status: verifying
- Created: 2026-12-11
- Target version: 1.7.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A new shop item kind `trinket`, worn in its own slot; the first trinket, the Sleeping Bed, puts every active companion to
sleep on its own when its energy falls too low.

## Requirements
- R1: New item kind `trinket` and group `trinkets` ("Trinkets" / "Schmuckstücke"), owned once (`stack = 1`), worn in one
  trinket slot (`db.caught.trinket`), separate from the charm slot. Use in the inventory wears it or takes it off (like a charm).
- R2: Sleeping Bed / Schlafsack (`sleepingBed`), price 700 AzeCoin, icon `Interface\Icons\INV_Misc_Bag_EnchantedRunecloth` (to check in
  game). Effect line: "Worn: a companion whose energy turns critical goes to sleep on its own."
- R3: While the bed is worn, each active companion whose energy zone moves from needy to critical (its own
  `profile.critical`) in a tick goes to sleep for `SLEEP_DURATION`, as the manual Sleep does, but:
  no hearts, no care streak, no `fedStreak`, no cost.
- R4: The bed never interrupts: it skips a companion that is already asleep, has a running training
  (`Arena.TrainingLeft(uid) > 0`) or is in a running companion duel. Such a companion is tried again at the next tick while
  its energy stays critical, until it slept once in that critical stretch.
- R5: The bed acts once per critical stretch: a companion the player wakes stays awake until its energy rose out of
  critical (by sleeping manually) and fell back in. Several active companions are handled each on their own.
- R6: Feedback: a journal line `care.autosleep`, a chat line "{name} lies down on the Sleeping Bed." and the existing
  sleep particle/pose on the panel. Taking the bed off stops it at once; a companion already asleep sleeps on.
- R7: SavedVariables: `caught.trinket` is sanitized on load (unknown id, not a trinket or not owned -> nil); retiring the
  item empties the slot.

## Non-goals
- No change to the sleep length, energy decay or what sleep does to the other needs.
- Nothing is sent to the guild (the published record already carries the sleep state the same way as a manual sleep).
- No second trinket yet; the slot is generic so the next one is a catalog entry plus its read.

## Design
- `Core/Minigames/Items.lua` (changed): `GROUPS` entry `trinkets`; catalog entry; `Items.Worn()` / `Items.Wear(id)` /
  `Items.TrinketActive(trinket)` (trinket field: `trinket = "autoSleep"`); `EFFECTS.trinket` (toggle, like charm);
  `SanitizePersisted` for `caught.trinket`; `Items.RETIRED` handling clears the slot.
- `Core/Minigames/AzeCaught.lua` (changed): `AzeCaught.AutoSleep(companion)` called in `live()` after `updateZones`:
  checks R3-R5, sets `companion.asleep`, journals. Per-companion flag `companion.bedDone` (true once slept in this
  critical stretch; cleared when the energy zone leaves critical/empty). Shares the sleep start with `Care("sleep")`
  through one local `startSleep(companion)` (no second copy).
- `Core/Game/Catcher.lua` (changed): passes `Duels.Busy()` to `AzeCaught.Tick(elapsed, now, busy)` (R4; the pure module
  does not read the client's Duels), prints the chat line for `TickResult.autoSlept`.
- `UI/ShopView.lua` (changed): the trinket group in the inventory shows the slot (as the charm group does): worn
  marker, Use = Wear / Take off.
- `UI/AzeCaughtPanel.lua` (changed): the chat line on `TickResult.autoSlept` (a list of companions), the sleep particle.
- `Locales/deDE.lua`: new keys. `README.md`, `CHANGELOG.md`.
- Data shape change: `db.caught.trinket` (string|nil); `CompanionState.bedDone` (true|nil). Both additive, sanitized.
- Message shape change: none.
- Pure logic lives in: `Items`, `AzeCaught`; no new WoW calls.

## Tasks
- [x] T1 (S): Items: group, `trinket` kind, slot functions, EFFECTS.trinket, sanitize, catalog guard kind check.
  Verify: `tests/test_items.lua` (buy, wear, take off, refuse a second buy, sanitize a stale slot).
- [x] T2 (M): AzeCaught.AutoSleep + startSleep refactor, `bedDone`, skip rules. Verify: new `tests/test_sleeping_bed.lua`.
- [x] T3 (S): ShopView trinket slot + Use text; panel chat line + particle. Verify: test_load, in game.
- [x] T4 (S): deDE keys, README item list, CHANGELOG line. Verify: locale test, `luajit tests/run.lua`.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: player wakes a critical companion -> it is not put back to sleep next tick. Pinned by: T2.
2. RF2: companion training when energy turns critical -> training not cancelled, sleep comes after it ends. Pinned by: T2.
3. RF3: three active companions, two critical -> both sleep, the third untouched. Pinned by: T2.
4. RF4: SavedVariables with `trinket = "charmLuck"` or an unowned/unknown id -> slot empty after load. Pinned by: T1.
5. RF5: a long tick/login where energy jumps from ok straight to critical (or empty) -> still caught. Pinned by: T2.

## Cross-cutting checklist (answer every line; "n/a" with a reason is fine)
- [x] Protocol: unchanged; the item is local, sleep state is published as today.
- [x] Stored data: additive `caught.trinket`, `companion.bedDone`; sanitized; older versions ignore them.
- [x] Trust model: n/a, no peer data.
- [x] Localization: only ids stored; texts via `Text[...]` + deDE.
- [x] Load order: unchanged, no new file (only a new test file in `tests/run.lua`).
- [x] Packaging: unchanged.
- [ ] UI layout: the trinket slot reuses the charm-slot row layout; check no overlap in the inventory in game.
- [x] 3D models: n/a (existing asleep pose).
- [x] Tests: `tests/test_sleeping_bed.lua` + test_items case.
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: new kind `trinket` with its own slot (user: "is a trinket").
- 2026-12-11: user answers: names Sleeping Bed / Schlafsack, group Trinkets / Schmuckstücke; trigger at critical;
  price 700 AzeCoin; own trinket slot; icon INV_Misc_Bag_EnchantedRunecloth accepted (in-game check stays in verify.md).

## Open questions
- none
