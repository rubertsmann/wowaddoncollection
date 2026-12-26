# 194 Tracking switch for loot and quest records: spec

- Status: verifying
- Created: 2026-12-25
- Target version: next release (not set)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
All tracking of loot places (`lootp`), quest line item counts (`qitems`) and quest screens (`qseen`) sits behind one option.

## Requirements
- R1: One option "Track loot places and quest items", off by default, stored in `db.ui.tracking`.
- R2: Off: loot windows, loot lines (for `lootp`), quest line item counts and quest screens are not read or stored.
- R3: Off: my `lootp`/`qitems` are neither announced nor sent; those of others are neither asked for nor stored.
- R4: Off: item tooltips get no "Drops in" line. The Drops table and the Quests tab say that tracking is off.
- R5: Records already stored are kept. Recipe drop alerts and every other record kind work as before.
- R6: On: everything works as before the switch; the privacy switches still decide what is shared.

## Non-goals
- No fix of the open problems inside the tracking (no HELLO after a plain blue loot, secret NPC GUID in
  `Api.questGiverUnit`, unguarded loot chat line). They can still occur while the option is on; the unguarded loot chat
  line is also read by the recipe drop alerts.
- The Quests tab itself stays: the lines are shipped data, done/in log is read live when it is open.

## Design
- `Core/Data/Privacy.lua`: `Tracking`, `SetTracking`, `Tracks(kind)`; `Shares` also asks `Tracks`.
- `Core/Net/Sync.lua`, `Core/Net/Communication.lua`: `environment.tracks`; off = held revision is infinite (nothing is
  pulled, open pulls end) and `store` refuses.
- `Core/Game/Drops.lua`, `Core/Game/Events.lua`: early return before anything is read. `UI/Alerts.lua`: option section,
  dependent switches greyed out. `UI/Window.lua`: hints.
- Data shape: `db.ui.tracking` (true or absent), no schema change. Messages: none changed.

## Tasks
- [x] T1 (S): switch in Privacy. Verify: test_tracking_switch
- [x] T2 (S): gates in Drops, Events, Sync. Verify: test_tracking_switch
- [x] T3 (S): option, hints, German texts. Verify: test_load, test_locale_files
- [x] T4 (S): docs
- [ ] T5 (S): in-game check (verify.md)

## Review Focus (failure modes a happy-path test would miss)
1. RF1: switched off while a pull is open -> no more retries. Pinned by: T2
2. RF2: a record another member asked for passes on GUILD -> not stored. Pinned by: T2
3. RF3: the loot chat line also feeds recipe drops -> those keep working. Pinned by: T2, test_load

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged; a switched-off member looks like one without these records
- [x] Stored data: schema unchanged; absent = off
- [x] Trust model: unchanged; less peer data is stored
- [x] Localization: new texts through `Text`, German added
- [x] Load order: TOC unchanged
- [x] Packaging: unchanged
- [x] UI layout: a new section in the scrolling options page, same helpers; hints reuse existing text fields
- [x] 3D models: n/a: none
- [x] Tests: `tests/test_tracking_switch.lua`
- [x] Docs: README, CHANGELOG, docs/protocol.md, docs/status.md, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-25: the user asked for all this logic behind an option like the other ones, because the tracking causes many issues.
- 2026-12-25: off by default, one switch for both kinds and the quest screens (Claude's choice, same as the lockbox options).
- 2026-12-25: stored records are kept, not deleted, so switching on again loses nothing (Claude's choice).

## Open questions
- none
