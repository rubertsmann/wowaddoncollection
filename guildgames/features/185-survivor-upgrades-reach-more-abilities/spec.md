# 185 Survivor upgrades reach more abilities: spec

- Status: verifying
- Created: 2026-12-19
- Target version: next GuildGames minor (with 180, 183)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Make the Survivor upgrades volley, reach and haste work on the abilities that they logically fit, as the user asked.

## Requirements
- R1: Volley adds +1 to `count` for every ranged weapon: one more missile for projectile weapons, one more chain jump
  for chain lightning, one more strike for smite and starfall. Volley is offered while the tower owns any of them.
- R2: Volley's description names no "projectiles": "Every ranged attack hits once more: one more missile, chain jump
  or strike." (deDE too). The name stays Volley / Salve.
- R3: Reach widens thorns: the thorns ring (beyond the wall) is `(8 x bramble + TOWER_RADIUS) x area - TOWER_RADIUS`,
  so thorns alone without reach still only hit on touch. Reach is offered with only thorns owned.
- R4: Haste makes the barrier refill sooner and faster: pause x haste, refill per second / haste. Haste is offered with
  only the barrier owned.
- R5: Haste lowers the damage that charges one revenge shockwave: `REVENGE_THRESHOLD x haste`. The 1 s revenge
  cooldown stays. Haste is offered with only revenge owned.
- R6: Descriptions of haste and reach say so (en + deDE).

## Non-goals
- Penetration stays with projectile weapons. No new items, no changes to maxima or prices.

## Design
- Files touched: `Core/Minigames/Survivor.lua` (RANGED and HASTENED requirement lists, `thorns` in AREAS,
  WeaponStats volley for every ranged weapon, DefenseStats shieldPause/shieldRefill/bramble/revengeThreshold),
  `UI/SurvivorArena.lua` (descriptions), `Locales/deDE.lua`, tests `test_survivor.lua`, `test_survivor_abilities.lua`.
- Data shape change: none (run state only; DefenseStats gains `revengeThreshold`).
- Message shape change: none.

## Tasks
- [x] T1 (S): volley on chain and strikes + text. Verify: test "survivor upgrades: volley adds a shot to every ranged weapon, ..."
- [x] T2 (S): reach on thorns, haste on barrier and revenge. Verify: test "survivor abilities: haste refills the barrier and charges revenge sooner; reach widens the thorns"

## Review Focus
1. RF1: thorns without reach or bramble -> ring is exactly 0 (no pre-touch damage). Pinned by: T2 test.
2. RF2: an upgrade offered with nothing it upgrades -> volley/haste/reach requirement lists cover the new targets. Pinned by: T1, T2 tests.
3. RF3: balance -> the offline balance bots still pass (tests/survivor_bots.lua inside the suite).

## Cross-cutting checklist
- [x] Protocol: unchanged (local game).
- [x] Stored data: none.
- [x] Trust model: n/a, no peer data.
- [x] Localization: three changed keys, deDE updated; locale test green.
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: only tooltip text changes; thorns aura already widens with the ring.
- [x] 3D models: n/a.
- [x] Tests: two tests extended/added.
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions
- 2026-12-19: user asked: chain lightning, starfall and smite also count for volley, text not "projectiles"; thorns
  under reach; barrier under haste (faster recharge); revenge under haste (less damage needed, by percentage).
- 2026-12-19: reach on thorns scales the tower's contact radius by the area factor, so thorns alone stay touch-only
  and reach 4 adds about 8 px (same scale as one bramble level).
- 2026-12-19: the revenge 1 s cooldown is kept: it was added so revenge could not hold monsters off forever.

## Open questions
- none
