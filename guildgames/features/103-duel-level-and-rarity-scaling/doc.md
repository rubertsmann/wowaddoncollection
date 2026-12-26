# Duel level and rarity scaling

Status: done | Since version: 1.6.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every place where a player sizes up a fighter for a fight shows one **duel level** ("DLvl N"). It is the level of an
untrained normal creature with the same attack and defense, so rarity, creature type, spread, training, arena level,
hearts, hunger/thirst and arena buffs are all in it. Rarity now gives only a slight bonus to combat stats (elite
x1.05, rare x1.1, rare elite x1.2, world boss x1.3), so a world boss no longer one-shots a normal creature of its level.

## How to use
- UI: duel plate "DLvl N" (hover the name: duel level with its meaning, arena level, TLevel); NPC duel button tooltip
  (team range and each creature); team picker roster rows, slots and cards (hover: the same level lines); Abilities tab;
  Collection > Caught roster row ("DLvl N" then the TLevel icon); a creature's info panel under Combat; Collection >
  Duels, the kept teams of the last duel. Every hover over a companion or fighter (companion tooltip, cards, Abilities
  tab name and level, Companion view level line, companion model) lists the duel level, arena level and TLevel.
- Commands: `/ggd npcduel` and `/ggd` library lines print `DLvl<n>` next to `L<n>` (TLevel).

## How it works
- Formula: `Arena.DuelLevel(fighter) = max(1, floor((average - 10) / 2 + 0.5))` with average = (2 atk + 2 def + spd) / 5
  (feature 196; without a `spd`: (atk + def) / 2), stats clamped to
  1..`Arena.MAXIMUM_STAT`; garbage counts as 1 (`Core/Minigames/Arena.lua`).
- Rarity: `AzeCaught.COMBAT_RARITY` (`Core/Minigames/AzeCaught.lua`), used by my fighters, NPC duel creatures and the
  catch view alike.
- Data (SavedVariables): an NPC duel's kept fighter gains optional `dl` (duel level at the end of the fight). Entries
  kept before have none and show no level (their `l` is a TLevel). No schema bump.
- Messages: no change. The duel level is calculated from the `atk`/`def`/`spd` a snapshot already carries. Duels and arena
  fights need the exact same version, so 1.5.0 (old stats) is refused.
- Modules: Arena (DuelLevel), AzeCaught (rarity), DuelModel/Model (rows), DuelView, NpcDuelButton, TeamDialog
  (`AddLevelLines`), AbilitiesView, AzeCaughtPanel, DuelDev.

## Localization
New strings "DLvl {n}" and "DLvl (duel level): strength in a fight, from attack and defense." (enUS key, deDE
translated). The unused "Lv" and "Lv {level}" strings were removed; Survivor Dash keeps "Lv {n}" for its run level. Only numbers are stored.

## Limits and known issues
- Type weights stack with rarity: a demon world boss at the best spread can still one-shot a beast normal creature of
  the same level at the worst spread. The balance tests use type weights 1/1/1.
- Arena teams and pending fights sent before the update keep their old stats (replays of what was sent).
- 3-digit duel levels on the plate and slots need the in-game layout check.

## Verification
See [verify.md](verify.md).
