# 103 Duel level and rarity scaling: spec

- Status: done
- Created: 2026-12-10
- Target version: 1.6.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Every place a player judges a fighter's strength for a fight shows one level that matches how hard the fighter
actually hits and how much it can take, and a rare / elite / world boss creature is only slightly stronger than a
normal one of the same level instead of up to three times as strong.

## Background (why)
- Prod data (1.5.0): a caught "Lady Jaina Proudmoore" (catch level 70, world boss) has atk 686 / def 505 / vit 520
  (1820 HP). An elite (Grand Inquisitor Isillien) has 220 / 227 / 219 (766 HP), and a normal level-60 NPC duel creature about
  153 / 153 / 153 (535 HP). Jaina's basic attack deals about 1900 against Isillien and about 2500 (ratio clamped at 4)
  against the normal one: a one-shot.
- Cause 1: `AzeCaught.COMBAT_RARITY` multiplies every base stat by 1 / 1.5 / 1.4 / 1.8 / 3 (normal / elite / rare /
  rare elite / world boss). A level-70 world boss has the base stats of a level-220 normal creature; NPC duels stop at
  level 100.
- Cause 2: duel damage is `atk x clamp(atk/def) x power/40` (quadratic in attack) while health is `3.5 x vit` (linear),
  so a stat gap turns into a much bigger gap in hits to kill. Not changed here (see Non-goals).
- Neither level on screen says this: the duel plate's "Lv" is the arena level (+3% per level, from arena XP), and
  TLevel is catch level + rarity bonus (+5..+25) + hearts, with no cap on hearts, while in combat hearts count only as
  ±10% morale and training and arena level are left out. Jaina shows TLevel 141 and "Lv 1".

## Requirements
- R1: `AzeCaught.COMBAT_RARITY` becomes normal 1.0, elite 1.05, rare 1.1, rare elite 1.2, world boss 1.3. It applies
  wherever combat stats come from (my companions' fighters, NPC duel creatures, the catch view's stat bars), so they
  all move together.
- R2: one pure function `Arena.DuelLevel(fighter)` gives the duel level of a fighter snapshot:
  `max(1, floor(((atk + def) / 2 - 10) / 2 + 0.5))`, the level of an untrained normal creature with the same attack and
  defense (the inverse of the base formula `10 + 2 x level`). It includes rarity, type, spread, training, arena level,
  morale, hunger/thirst and running arena buffs, because all of them are already in atk/def. Garbage in (missing or
  non-number stats) gives 1, never an error.
- R3: duel contexts show the duel level as their level, with the arena level and TLevel kept in the tooltip:
  - duel battle plate "Lv" and its name tooltip (`UI/DuelView.lua`, `Core/View/DuelModel.lua`)
  - NPC duel button: team range "level {low}-{high}" and each creature's number (`UI/NpcDuelButton.lua`)
  - NPC duel kept team rows in the AzeCaught panel (`UI/AzeCaughtPanel.lua` fillTeamRow, stored `l`)
  - abilities view level of the selected companion (`UI/AbilitiesView.lua`)
  - team picker roster rows, slot buttons, carousel card and fighter tooltips (`UI/TeamDialog.lua`), in duel mode and
    in arena mode alike (both pick fighters to fight)
- R4: the companion roster row in the AzeCaught panel ("A{arena level} ★{TLevel}") shows the duel level in place of the arena level;
  TLevel stays (it is the care/board ranking value).
- R5: the catch view (a wild NPC's stat bars) shows the duel level that creature would have as an untrained caught
  companion at arena level 1, so a player sees its strength before catching it.
- R6: TLevel keeps its meaning and stays where it is a care / ranking value (companion info panel, streak line,
  guild board "tlevel", weekly winner, collection header). Arena level keeps its meaning and stays in the arena view's
  progress (XP bar, "Arena level N"). Neither is shown as "Lv" in a fight context any more.
- R7: one consistent label: "DLvl {n}" text everywhere R3-R5 list and in every fighter/companion hover (no new icon);
  the tooltip explains it once ("DLvl (duel level): strength in a fight, from attack and defense").
- R8: no wire or engine change: the duel level is calculated from the atk/def a fighter snapshot already carries.
- R9: duels and arena fights against older versions are refused. This is the existing exact-version gate (duel `inv`
  carries `ver`, a different one is declined with `version`; arena challenge/answer/counter/bet need equal record `ver`,
  else the fight is void and stakes come back), so 1.6.0 refuses every 1.5.0 duel and arena fight with the old stats.
  Pinned by tests, no new gate code.
- R10: offline balance tests pin hits to kill with the basic attack (power 40, maximum roll) for untrained fighters at
  arena level 1: two creatures of the same level never one-shot each other, whatever their rarity (world boss vs
  normal, world boss vs elite, elite vs normal), at levels 10, 60 and 100; and the table in "Expected numbers" is
  reproduced. No damage formula change.

## Non-goals
- No change to the duel damage formula, health formula or ratio clamp, and no single-hit cap (user: only tests, R10).
  The quadratic damage stays; with R1 a world boss needs 3 basic hits on a normal one of its level (was 1), the normal one 6 on the boss.
- No change to TLevel's formula, `RARITY_BONUS`, catch chance, catch rewards or the guild board.
- No rescaling of snapshots already stored or sent (old arena teams, pending arena fights keep their stats; they are
  replays of what was sent).
- Survivor Dash's "Lv" (run level) is unrelated and stays.

## Design
- `Core/Minigames/AzeCaught.lua` (changed): `COMBAT_RARITY` values (R1); the comment above it updated.
- `Core/Minigames/Arena.lua` (changed): `Arena.DuelLevel(fighter)` next to `Arena.Fighter` (R2). One helper, used by
  every view below; no view repeats the formula.
- `Core/View/DuelModel.lua` (changed): plate row `level = Arena.DuelLevel(fighter)`, plus `arenaLevel = fighter.al`,
  `tlevel = fighter.tl` for the tooltip (R3).
- `UI/DuelView.lua` (changed): plate "Lv {n}" = duel level; name tooltip lines "Duel level N", "Arena level N",
  "TLevel N" (when known).
- `UI/NpcDuelButton.lua` (changed): range and per-creature numbers from `Arena.DuelLevel(fighter)` instead of `tl`.
- `Core/Minigames/NpcDuels.lua` (changed): kept fighter stores `dl` (duel level at the end of the fight) next to the
  old `l`; `fillTeamRow` in `UI/AzeCaughtPanel.lua` shows `dl`, and for old entries without `dl` shows nothing
  (the old `l` was a TLevel and would mislead). `NpcDuelFighter` doc comment fixed.
- `UI/AbilitiesView.lua` (changed): level = duel level of `Arena.Fighter(companion)`.
- `UI/TeamDialog.lua` (changed): roster row info "Lv {duel} {atk}/{def}/{spd}/{vit}" (TLevel moves to the tooltip), slot
  buttons, carousel card and tooltip use the duel level; the tooltip lists arena level and TLevel.
- `Core/View/Model.lua` (changed): roster entry gets `duelLevel` (from `Arena.Fighter`); npc view gets `duelLevel` from
  `CombatStats` (vit derived as in `Arena.Fighter`, arena level 1, no training). `UI/AzeCaughtPanel.lua` row info
  and catch view show them (R4, R5).
- `Locales/*` (changed): "Duel level {level}", "Duel level: strength in a fight, from attack and defense." (enUS + deDE).
- `UI/DuelDev.lua` (changed): `/ggd` lines print `DL` next to `L` (TLevel) for balance checks.
- Data shape change: NPC duel kept fighter gains optional `dl` (integer, SafeInteger 1..Arena.MAXIMUM_STAT). Additive,
  old entries keep working.
- Message shape change: none.
- Pure logic lives in: Arena (DuelLevel), AzeCaught (rarity), Model / DuelModel (rows). WoW calls only in `Core/Game/Api.lua`.

### Expected numbers after R1 (same spread/training as today)
| Fighter | atk / def now | duel level now | atk / def after | duel level after |
|---|---|---|---|---|
| Jaina (world boss, catch level 70, trained) | 686 / 505 | 293 | ~297 / ~219 | ~124 |
| Isillien (elite) | 220 / 227 | 107 | ~154 / ~159 | ~73 |
| normal level-60 NPC creature, arena level 7 | ~153 / 153 | ~72 | unchanged | ~72 |
| untrained normal TLevel 20 | 50 / 50 | 20 | unchanged | 20 |
Jaina's remaining lead comes from catch level 70 and her training, which is earned; the rarity part drops from x3 to x1.3.

## Tasks
- [x] T1 (S): `COMBAT_RARITY` 1.0/1.05/1.1/1.2/1.3 and its comment. Verify: `tests/test_duel_level.lua` stats of a world
  boss vs a normal one of the same level differ by at most x1.3 (± spread); existing arena/duel tests updated where they pin old numbers.
- [x] T2 (S): `Arena.DuelLevel` + tests (normal untrained = its level, garbage -> 1, nil -> 1, huge stats clamp, a 1.5.0
  peer snapshot without `tl`). Verify: `test_duel_level.lua`.
- [x] T3 (M): DuelModel + DuelView plate and tooltip. Verify: DuelModel row test (level = duel level, arenaLevel/tlevel
  present); `tests/test_duel_view_layout` (or the existing overlap test) still passes with 3-digit levels.
- [x] T4 (S): NpcDuelButton range and per-creature number. Verify: test on the tooltip lines builder (or READ-ONLY
  if it has no pure part) + in-game step.
- [x] T5 (S): NpcDuels kept `dl`, Clean accepts it, AzeCaughtPanel row shows it (nothing for old entries). Verify:
  NpcDuels test (keep/clean round trip, old entry without `dl`).
- [x] T6 (M): TeamDialog roster/slot/card/tooltips and AbilitiesView. Verify: in-game QA, roster row text fits (FitText),
  no overlap with 3-digit level.
- [x] T7 (S): Model roster `duelLevel`, AzeCaughtPanel roster row (R4), catch view duel level (R5). Verify: Model tests.
- [x] T8 (S): locales enUS/deDE, `/ggd` DL output. Verify: locale key test.
- [x] T9 (S): balance tests (R10) in `tests/test_duel_level.lua`: hits to kill from `Duel.MaximumHealth` and
  `DuelMoves.DamageAmount` (roll 1) for the matchups listed in R10. Verify: luajit summary line.
- [x] T10 (S): version gate tests (R9): a duel `inv` with another `ver` is declined `version`; an arena fight whose
  records' `ver` differ is void. Reuse/extend the existing duel and arena tests. Verify: luajit summary line.
- [x] T11 (S): docs: README (what duel level is, rarity change), CHANGELOG, doc.md, `docs/protocol.md` note that
  `tl` stays display only. Verify: review.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a peer on 1.5.0 invites to a duel or answers an arena challenge -> declined / void (`version`), stakes back;
   a 1.5.0 snapshot seen anyway (old arena history) shows its duel level from atk/def without error. Pinned by: T10, T2.
2. RF2: a 3-digit duel level (Jaina ~124, old snapshots ~293) on the plate, roster row and slot buttons -> fits, no
   overlap (`docs/ui-rules.md`). Pinned by: T3, T6.
3. RF3: old NPC duel kept teams store `l` = TLevel -> shown as nothing, not mislabelled as duel level. Pinned by: T5.
4. RF4: stored arena teams / pending arena fights from before the change keep their old stats and outcome (replay of
   what was sent) -> `Arena.Fight` result unchanged. Pinned by: T1 (existing fight replay test).
5. RF5: the catch view's stat bars after the nerf -> world boss bars no longer overflow ("over") at normal levels;
   `CombatScale` unchanged. Pinned by: T7.

## Cross-cutting checklist (answer every line; "n/a" with a reason is fine)
- [x] Protocol: unchanged (no new field). Fights need the exact same addon version already, so 1.5.0 is refused (R9).
- [x] Stored data: NPC duel kept fighter gains optional `dl`; additive, Clean accepts its absence; no `Store.SCHEMA` bump.
- [x] Trust model: peer atk/def are already SafeInteger-clamped by `Arena` Clean; DuelLevel clamps again; nothing new
  shown from peer strings.
- [x] Localization: two new strings (enUS + deDE); only numbers stored.
- [x] Load order: n/a, no new file (DuelLevel lives in Arena.lua, loaded before every view).
- [x] Packaging: n/a, no new file.
- [x] UI layout: 3-digit levels in plate, roster row, slot buttons, AbilitiesView label: overlap tests or FitText; icon
  + tooltip for the duel level, no new long text.
- [x] 3D models: n/a.
- [x] Tests: new `tests/test_duel_level.lua`; adversarial: nil fighter, string stats, NaN, 0, MAXIMUM_STAT, old snapshot.
- [x] Docs: README, CHANGELOG, doc.md, docs/protocol.md (duel level note). docs/status.md does not exist in GuildGames.

## Decisions (user answers and design choices, newest last)
- 2026-12-10: the shown fight level must explain strength in a duel; TLevel and arena level do not (user). -> one
  duel level from atk/def (R2), used everywhere a fight is judged (R3-R5).
- 2026-12-10: rarity must only give a slight bonus, steps of about 0.1 (user). -> 1.0/1.1/1.1/1.2/1.3 (R1).
- 2026-12-10: duel level formula uses atk and def only: vit is derived from them and speed only orders turns.
- 2026-12-10: no engine change in this feature, so 1.5.0 and 1.6.0 clients stay in sync in a duel.

- 2026-12-10: refuse duels and arena fights with older versions (user). The exact-version gate already does it (R9).
- 2026-12-10: no single-hit cap; write tests for the damage calculation instead (user) (R10).
- 2026-12-10: elite below rare: 1.0 / 1.05 / 1.1 / 1.2 / 1.3 (user) (R1).
- 2026-12-10: the duel level is shown as "Lv {n}" text, no icon (user) (R7).
- 2026-12-10: arena challenges opened on 1.5.0 and still open after the update are left to run out (24 h); a few
  fights may still use the old stats (user).
- 2026-12-10: TLevel stays as it is (hearts uncapped): it is the care/board ranking, the duel level covers strength (user).
- 2026-12-10: no "much stronger" warning or level colouring; only the numbers (user).
- 2026-12-10: NPC duel AzeCoin reward unchanged although elite NPC teams get weaker (user).
- 2026-12-11: build: the roster row, slot and card tooltips list duel level (with its explanation), arena level and
  TLevel through one helper `TeamDialog.AddLevelLines`; the creature info panel shows "Duel level N" under Combat. The
  unused "Lv" string is gone (every level now uses "Lv {n}").
- 2026-12-11: the duel level is labelled "DLvl" everywhere (user), replacing "Lv {n}" / "Duel level N" in duel
  contexts; Survivor Dash keeps "Lv" for its run level.
- 2026-12-11: every hover over a companion or fighter shows the duel level lines (user): one helper
  `UIHelpers.AddLevelLines` in the companion tooltip, cards, arena replay names, the Abilities tab name/level hover, the
  Companion view's fighter tooltip, and my companion's model info panel (its own duel level, not the wild creature's).
- 2026-12-11: balance tests use type weights 1/1/1. Known: type weights still stack with rarity; a demon world boss
  (attack x1.3) at the best spread against a beast normal one at the worst spread can still one-shot it. Reported to
  the user, not changed here.

## Open questions
- none
