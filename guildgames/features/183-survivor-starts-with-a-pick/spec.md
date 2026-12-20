# 183 Survivor starts with a pick: spec

- Status: verifying
- Created: 2026-12-19
- Target version: 1.16.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A Survivor run no longer starts with the fire bolt: it opens with the level-up cards, and at least one card is an attack.

## Requirements
- R1: A new run owns no ability (no fire bolt, no cooldown).
- R2: The run opens with the cards (OFFER_SIZE) and nothing moves (time, spawns) until one is picked.
- R3: While the tower owns no attack, every offer holds at least one attack (the last card makes room for one).
- R4: Once an attack is owned, offers are drawn as before.
- R5: The first cards have their own title ("Pick your first item").

## Non-goals
- No change to abilities, payouts or the monster curve.

## Design
- `Core/Minigames/Survivor.lua`: `NewRun` starts with `items = {}`, `cooldowns = {}` and `choices = Offer(run)`;
  `Offer` swaps the last card for a random open attack when none was drawn and the tower owns no attack.
- `UI/SurvivorArena.lua`: `Start` shows the cards; `showCards` picks the first-pick title.
- `Locales/deDE.lua`: "Pick your first item".
- Tests: `boltRun` helper keeps the old start for unit tests that set up abilities; new start test in
  `tests/test_survivor.lua`; UI test asserts the first cards. `tools/survivor_sim.lua` start builds clear the cards.
- Data / message shape: none (runs are local, not saved beyond the pending stake).

## Tasks
- [x] T1 (S): NewRun + Offer guarantee. Verify: test_survivor "survivor start: ..."
- [x] T2 (S): UI first cards + title + German. Verify: test_games_ui survivor run test
- [x] T3 (S): tests, sim, README, CHANGELOG. Verify: `luajit tests/run.lua`

## Review Focus
1. RF1: a passive taken first leaves the tower without an attack -> the next offer still holds an attack (test).
2. RF2: balance bots and the balance test still pass with a random first weapon (test_survivor_balance).
3. RF3: a pending stake and /reload during the first pick: the run is booked as lost before 1:00, as before (unchanged code path).

## Cross-cutting checklist
- [x] Protocol: unchanged. - [x] Stored data: unchanged. - [x] Trust model: n/a. - [x] Localization: one new string, deDE filled.
- [x] Load order / packaging: n/a. - [x] UI layout: the existing card layout. - [x] 3D models: n/a.
- [x] Tests: listed above. - [x] Docs: README, CHANGELOG.

## Decisions
- 2026-12-19: the user asked to remove the default fire bolt ("default fireball") and open the cards from the start with at least one weapon. The guarantee holds while no attack is owned, so a passive first pick never locks a run without any attack on offer.
