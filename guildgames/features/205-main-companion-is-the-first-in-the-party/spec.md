# 205 Main companion is the first in the party: spec

- Status: verifying
- Created: 2026-12-26
- Target version: next minor (unreleased)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | builds on [202 party order](../202-party-order-from-the-library/spec.md)

## Goal
The first companion of the party is the main companion: every game that draws a companion draws this one.

## Requirements
- R1: `AzeCaught.Main()` is party place 1, nil with an empty party.
- R2: Companion Dash, Companion Surfer and Companion Survivor show and play with the main companion, whichever one the
  carousel shows. A new order is seen at once, except in an open run.
- R3: When place 1 changes hands (swap, move from the box, main one stored, released or dead), the new main companion is
  the shown one. After a login or `/reload` the main companion is shown.
- R4: The carousel still pages to the others for care, training and names; that does not change the main companion.
- R5: The gold dot in the party belt marks the main companion; its tooltip and the box icon's tooltip say so.

## Non-goals
- The guild still sees the strongest companion (its ranking is by TLevel).
- Duels keep their rule: the party in order, so the main companion leads unless it has fainted.

## Design
- `Core/Minigames/AzeCaught.lua` (changed): `Main()`, local `followMain()` in `leaveActive`, `MoveToParty`,
  `ReorderParty`; `SanitizePersisted` starts with the main companion shown.
- `UI/RunnerView.lua`, `UI/LaneRunnerView.lua`, `UI/SurvivorArena.lua` (changed): `Main()` instead of `Active()`.
- `UI/CompanionBox.lua`, `UI/AzeCaughtPanel.lua`, `Locales/deDE.lua` (changed): dot and tooltips.
- Data shape change: none (`shownID` stays, reset at load). Message shape change: none.

## Tasks
- [x] T1 (S): main companion rules. Verify: `test_companion_box` "the first of the party is the main companion"
- [x] T2 (S): the three games. Verify: `test_load` "every game with a companion plays with the first of the party"
- [x] T3 (S): dot, tooltips, German. Verify: `test_load` party view test, locale tests
- [x] T4 (S): README, CHANGELOG, doc.md, test commands. Verify: `test_load` test command check
- [ ] T5 (S): in-game check. Verify: checklist in verify.md

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the carousel shows another companion when a game opens -> the game still draws the main one. Pinned by: T2
2. RF2: the main companion leaves the party -> the next one takes over; empty party -> none, games locked. Pinned by: T1

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, nothing new is sent
- [x] Stored data: schema unchanged, no migration
- [x] Trust model: n/a, no peer data
- [x] Localization: two texts, German done
- [x] Load order: no new files, TOC unchanged
- [x] Packaging: unchanged
- [x] UI layout: the existing dot, no new element
- [x] 3D models: existing views
- [x] Tests: `test_companion_box.lua`, `test_load.lua`
- [x] Docs: README, CHANGELOG, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-26: the first in the team order is the main companion, also for all games that display the character. (user)
- 2026-12-26: the carousel stays, for care of the others; a new main companion and a login bring the main one up. (design)
- 2026-12-26: the guild list keeps the strongest companion. (design)

## Open questions
- none
