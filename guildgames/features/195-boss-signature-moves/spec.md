# 195 Boss signature moves: spec

- Status: verifying
- Created: 2026-12-26
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | builds on [118](../118-ability-books-from-dungeon-boss-abilities/spec.md)

## Goal
The 20 most memorable dungeon bosses teach the thing players remember them for (Herod spins, Whitemane resurrects), and
no other boss gets a move that misreads its ability.

## Requirements
- R1 20 bosses have a hand-made move: own name, effects, numbers, element, icon, EN/DE text.
- R2 No two signature moves share the same effects, numbers and element.
- R3 Herod's Whirlwind visibly spins the companion on every hit (not with reduced battle effects).
- R4 Whitemane's Resurrection brings one fainted team member back, once per duel and side.
- R5 Ids stay `boss<npc>` and the learner type stays: owned books and learned moves stay valid and get the new move.
- R6 Every signature move wins 25-75% against the catalog legendaries, tested one by one.
- R7 26 other bosses whose keyword mapping was wrong get a fitting shared kind and element.

## Non-goals
- Own moves for the remaining 152 bosses; raid bosses; how books are earned or sold; turn order (196).

## Design
- `Core/Minigames/DuelAbilities.lua`: `BOSS_SIGNATURES` by npc id; `bossMove` uses it for kind `signature`; effect
  `revive`; optional move field `show`.
- `Core/Minigames/Duel.lua`: `side.revived` in the checksum.
- `Core/View/DuelModel.lua`, `UI/DuelView.lua`: the `spin` step.
- `tools/boss_move_data.py`: `SIGNATURES` and `OVERRIDES`; the data file stays generated.
- Stored data and messages: no change of shape; duels already require the same addon version on both sides.

## Tasks
- [x] T1 signature table, `revive`, `spin`
- [x] T2 mapping overrides, data regenerated
- [x] T3 tests, per-move balance, tuning (Death Pact and Coldbringer's Armor lowered from 75%)
- [x] T4 DE, docs, changelog, deploy
- [ ] T5 the user's in-game check

## Review Focus
1. RF1 Resurrection with nobody fainted, or a second time -> only the hit, the revive is not used up.
2. RF2 The last companion faints -> the duel ends.
3. RF3 The spin is cut short -> the model faces the right way again.
4. RF4 A book or learned move from before -> still valid.

## Cross-cutting checklist
- [x] Protocol unchanged; stored data unchanged; trust model n/a; load order and packaging n/a (no new shipped file)
- [x] Localization: 40 DE keys
- [x] 3D models: `view.Face` of `UI/ModelView.lua`
- [x] Tests: `tests/test_boss_signatures.lua`, `test_duel_balance`, `test_dungeons`

## Decisions
- 2026-12-26 (user): moves must fit their boss; Herod's is a spinning attack.
- 2026-12-26 (user): 20 interesting bosses, e.g. last bosses; the list was accepted ("sounds good for now").
- 2026-12-26 (claude): Resurrection also deals damage, so its slot is never dead while nobody has fainted.
- 2026-12-26 (claude): well-known generic words ("Whirlwind") are allowed as names, without the boss's name in front.
- 2026-12-26 (claude): moves already learned change with the update; the change log says so.

## Open questions
- none
