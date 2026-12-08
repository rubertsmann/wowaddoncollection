# B017 Catch chance always 20 percent and charms do not change it

- Status: fixed
- Severity: S2
- Reported: 2026-12-08
- Found in: live 1.3.0
- Fixed in: 1.4.0
- Links: [log](log.md), [B016](../B016-catch-line-names-the-creature/bug.md) (same report)

## Report
- Who saw it: the user
- Build / version: live 1.3.0
- Where: AZEcaught, open world, solo, in combat
- What happened (their words): "review the trinkets in guild games and the catch mechanic - the log showed always 20%
  chance even when a pet is escaped and even though the item was selected and in use."
- Expected: the chance follows the moment of the throw, and an equipped charm (Steady Hand) improves it
- How often: always

## Reproduction
- Steps: equip Steady Hand, throw at any enemy, let it escape: "<name> slipped out of the rope (20.0% chance)."
- Offline repro: `azecaught: the roll uses the time to the death, not the health (hidden health no longer means 20%)`

## Root cause
`Core/Minigames/AzeCaught.lua` `AzeCaught.Chance` (and `AzeCaught.Throw`): the chance came from the NPC's health, and
this client hides NPC health everywhere (feature 039 log: every reading `health=hidden`); a hidden health counted as
THROW_HEALTH 35%, so every normal NPC rolled at CHANCE_AT_THROW_HEALTH 20%. Steady Hand only moved the 10% best-moment
health, which never applies to an unknown health. The other charms work as written: Lucky Charm and Rare Lure change
the reward, Second Chance a throw that ended too slow; Delicious Meat forces the roll.

## Fix
- Decision (the user, 2026-12-08): "change the chance mechanic from "hp" to - started catch - to death, this also aligns
  it with high crit classes."
- Change: `AzeCaught.Chance(elapsedSeconds, classification)`: CHANCE_AT_BEST 90% up to BEST_TIME 1.0 s after the throw,
  then linear to CHANCE_AT_WINDOW_END 20% at CATCH_WINDOW 3 s; rarity malus and the 5% floor unchanged. `OnDeath` rolls
  with the elapsed time and returns it (`result.elapsed`); the escape line says it. Steady Hand: value 1.5 (best time
  1.5 s). The rope ring shows the best chance before the throw and the live, falling chance while armed
  (`Catcher.ColorRing`); the best-moment pulse and ping are gone (no health to drive them). Traps pay the 0 s chance (as
  before: the best-moment reward). The 35% health gate for the throw stays where the health is readable. Dev
  `/gg caught chance` shows the time breakdown. README and locale (deDE) updated.
- Regression test: FAIL before: `tests/test_azecaught.lua:67: killed 0.5 s after the throw: 0.2`; passes after. Plus the
  rewritten curve, rarity, quality, Steady Hand (test_item_batch) and icon style (test_load) tests.
- Protocol / schema: unchanged (the chance is local; throw records are session-only; the charm id and stored shape stay).
- CHANGELOG: two "Changed:" lines under Unreleased.

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | `377 passed, 1 failed` (the 1 is test_model_view, from the concurrent 086 work) | pass | 2026-12-08 |
| chance follows the time | throw, kill fast / slow, read the roll line in `/gg caught log 5 roll` (`elapsed`, `chance`) | NOT-VERIFIED | needs the user | | |
| Steady Hand | equip it, kill 1.2-1.5 s after the throw: chance 90% | NOT-VERIFIED | needs the user | | |
| ring falls while armed | watch the ring after a throw | NOT-VERIFIED | needs the user | | |

## Open questions
- Is 1 s best / 3 s window right for melee and casters alike? (needs: user, after play)

## Accepted gaps
- none yet
