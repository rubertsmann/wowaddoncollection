# Survivor passive build abilities

Status: verifying | Since version: unreleased (target 1.14.0) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Survivor abilities come in three groups of at most five each: attacks (deal damage on their own), upgrades (make
owned abilities better) and passive effects (act on their own). Ten new upgrades and passive effects make a defensive
tower that holds monsters at its wall: venom spikes, bramble ring, siphon, bulwark, retribution, overgrowth (upgrades)
and revenge, last stand, frost aura, undying (passive effects).

## How to use
- UI: Games > Survivor. Level-up cards show the group as a coloured corner (red attack, gold upgrade, green passive
  effect; its name on hover) and, for a new ability, the slots it fills ("3/5"). An upgrade appears only while the
  tower owns something it upgrades (venom needs thorns or deflect, bulwark needs the barrier, ...). When nothing can
  level any more the card is a plain heal (+25). The HUD shows three rows of up to five icons: attacks at the bottom,
  passive effects above, upgrades on top.
- Commands: none.

## How it works
| Key | Group | Max | Effect per level |
|---|---|---|---|
| venom | upgrade (thorns, deflect) | 5 | thorns/deflect hits poison 3 s for 4 x level dmg/s (refreshed, not stacked) |
| bramble | upgrade (thorns) | 4 | thorns hit monsters within 8 x level px of the wall |
| siphon | upgrade (thorns, deflect) | 5 | heals 4% x level of thorns, deflect and venom damage dealt |
| bulwark | upgrade (barrier) | 4 | barrier +5, refill pause 3 - 0.5 x level s, refill +25% |
| retribution | upgrade (barrier) | 4 | a breaking barrier blasts radius 55: capacity x (0.6 + 0.3 x level) |
| overgrowth | upgrade (regen, leech, siphon) | 4 | healing above full health fills a green shield up to 10 x level |
| revenge | passive | 5 | every 30 damage taken (barrier included): 12 x level around the tower, radius 60, at most once a second |
| laststand | passive | 3 | below 40% health: 10% x level less damage, healing x (1 + 0.5 x level) |
| frostaura | passive | 4 | monsters within 45 + 5 x level px of the wall move 8% x level slower |
| undying | passive | 3 | once per run at 0 health: back with 20/35/50% health, 2 s without damage |

Damage order: barrier, overgrowth shield, health. Might scales venom, revenge and retribution; reach scales bramble,
frost aura, revenge and retribution. Numbers live in `Survivor.DefenseStats`; groups, caps and gating in
`Survivor.ITEMS` (`kind`, `requires`), `Survivor.MAXIMUM`, `Survivor.Unlocked`, `Survivor.Offer`.
- Data (SavedVariables): none (runs live in memory). Messages: no change.
- Effects: poisoned monsters tinted green, the thorns aura widens with bramble, a faint frost ring, a green glow for
  overgrowth, blast rings for revenge and retribution, a gold ring, burst and flash when undying fires.

## Balance
`tools/survivor_balance.lua` (bots in `tests/survivor_bots.lua`): see evidence/baseline.txt and evidence/after.txt.
Every bot run ends; the best return per stake did not rise. A passive-first bot still falls in the first minute
(open question Q1 in spec.md).

## Localization
20 new strings (names, card texts, group names, the heal card) in deDE; Siphon, Bulwark, Overgrowth and Attack reuse
existing keys.

## Limits and known issues
- A tower holds 5 attacks (was 6).
- The defensive build needs a few attacks first: see spec.md Q1.

## How it was verified
See [verify.md](verify.md).

## Changelog line
Survivor: abilities in three groups of five (attacks, upgrades, passive effects) and ten new abilities for a
defensive tower.
