# 138 Survivor passive build abilities: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Survivor abilities come in three groups of at most five each (attacks, upgrades, passive effects), and ten new
upgrades and passive effects make a defensive tower that holds monsters at its wall a real build next to the weapon
builds.

## Background (code as it is today)
- `Core/Minigames/Survivor.lua`: 13 weapons and 12 passives in `Survivor.ITEMS` (`kind = "weapon" | "passive"`);
  the offer is 3 random items that can still level (`Survivor.Offer`); at most 6 weapons (`MAXIMUM_WEAPONS`), no
  limit on passives. Every run starts with the fire bolt (level 1), which it keeps.
- The 12 "passives" today are two different things: items that only make other abilities better (might, haste,
  volley, pierce, reach) and items that act on their own (armor, vitality, regen, thorns, deflect, barrier, leech).
- Defense numbers in one place: `Survivor.DefenseStats`; contact damage in `moveEnemies`, regen in `step`.
- Today nothing builds on the defensive items, so a defensive tower only hurts what touches it and weapons win the pick.
- HUD: owned items are 15 px icons, weapons in the bottom row, passives above (`UI/SurvivorArena.lua:220`, `:731`).
- Fallback card when nothing can level: "vitality" (`Survivor.Offer`), which `Choose` levels like an item.

## The three groups

| Group (`kind`) | Meaning | Cap | Items |
|---|---|---|---|
| Attack (`active`) | deals damage on its own cooldown | 5 | the 13 weapons (fire bolt from the start) |
| Upgrade (`upgrade`) | does nothing alone, makes owned abilities better | 5 | might, haste, volley, pierce, reach + new: venom, bramble, siphon, bulwark, retribution, overgrowth |
| Passive effect (`passive`) | acts on its own, all the time | 5 | armor, vitality, regen, thorns, deflect, barrier, leech + new: revenge, laststand, frostaura, undying |

Gating rule (one rule, no exceptions): **every upgrade names what it upgrades (`requires`) and is offered only while
the tower owns at least one of those; attacks and passive effects are never gated.** An upgrade whose target is the
fire bolt (might, haste, volley, pierce) is therefore always open; the rule still lists its targets so a future change
to the starting weapon cannot leave a dead card.

| Upgrade | Requires (any of) |
|---|---|
| might | any attack, thorns, deflect, revenge, retribution (everything that deals damage) |
| haste | any attack |
| volley, pierce | bolt, arcane, shadow, arrows, fireball, icelance, knives, axe (projectile attacks) |
| reach | cleave, nova, fireball, smite, starfall (area attacks), bramble, frostaura, revenge, retribution (area effects) |
| venom, siphon | thorns, deflect |
| bramble | thorns |
| bulwark, retribution | barrier |
| overgrowth | regen, leech, siphon |

## The ten new abilities

All use `might` for damage and `reach` for areas like the rest. Numbers are starting values; T7 tunes them and logs
the final table as a DEVIATION if they move.

| # | Key | Name (enUS) | Group | Max | Per level | Card text |
|---|---|---|---|---|---|---|
| 1 | `venom` | Venom spikes | upgrade | 5 | thorns/deflect hits poison the attacker 3 s for 4 dmg/s (refreshes, no stacking) | Thorns poison attackers: 4 damage per second for 3 s. |
| 2 | `bramble` | Bramble ring | upgrade | 4 | thorns also hit monsters within 8 px x level of the wall, before they touch | Thorns reach 8 px further out. |
| 3 | `siphon` | Siphon | upgrade | 5 | heals 4% x level of the thorns, deflect and venom damage dealt | Heals 4% of the damage thorns, deflect and venom deal. |
| 4 | `bulwark` | Bulwark | upgrade | 4 | barrier +5 capacity, refill pause 3 s -> 3 - 0.5 x level s, refill speed +25% | Barrier +5, refills sooner and faster. |
| 5 | `retribution` | Retribution | upgrade | 4 | a breaking barrier blasts around the tower: radius 55, damage = capacity x (0.6 + 0.3 x level) | A breaking barrier explodes for its strength. |
| 6 | `overgrowth` | Overgrowth | upgrade | 4 | healing above full health fills a green shield up to 10 x level (absorbs after the barrier) | Healing at full health becomes a shield of up to 10. |
| 7 | `revenge` | Revenge | passive | 5 | every 30 damage taken (health or barrier) releases a shockwave: 12 x level dmg, radius 60, push 15 px | Every 30 damage taken strikes back around the tower. |
| 8 | `laststand` | Last stand | passive | 3 | below 40% health: 10% x level less damage taken, all healing x (1 + 0.5 x level) | Below 40% health: 10% less damage, heal 50% more. |
| 9 | `frostaura` | Frost aura | passive | 4 | monsters within 45 + 5 x level px move 8% x level slower (stacks with the nova slow) | Monsters near the tower move 8% slower. |
| 10 | `undying` | Undying | passive | 3 | once per run: at 0 health the tower comes back with 20/35/50% health and takes no damage for 2 s | Once per run the tower rises again with 20% health. |

Icons (classic paths, checked by the dev probe through `Survivor.ICONS`; `SetTextureOr` colour fallback):
venom `Ability_Creature_Poison_02`, bramble `Spell_Nature_StrangleVines`, siphon `Spell_Shadow_DeathPact`,
bulwark `Ability_Warrior_ShieldWall`, retribution `Spell_Holy_AuraOfLight`, overgrowth `Spell_Nature_Tranquility`,
revenge `Ability_Warrior_Revenge`, laststand `Spell_Holy_AshesToAshes`, frostaura `Spell_Frost_FrostArmor02`,
undying `Spell_Holy_Resurrection`.

## Requirements
- R1: Every item has one of the three groups (`kind = "active" | "upgrade" | "passive"`); the existing items are
  regrouped as in the table, their numbers unchanged.
- R2: Caps: at most 5 attacks, 5 upgrades and 5 passive effects (`Survivor.MAXIMUM = { active = 5, upgrade = 5,
  passive = 5 }`, replaces `MAXIMUM_WEAPONS = 6`). A full group offers only its owned items that can still level.
- R3: Gating: every upgrade has a non-empty `requires` and is offered only while one of them is owned; no attack or
  passive effect has `requires` (a test walks all items). An owned upgrade is never taken away.
- R4: The fallback when nothing can level is a plain heal (+25 health) that adds no item and no group slot (today's
  "vitality" fallback would add a sixth passive effect under the cap).
- R5: The ten new abilities exist with the listed group, maximum, icon, colour, enUS + deDE name and card text, and do
  what "Per level" says; each pinned by an offline standoff test like the existing thorns/deflect test. Their numbers
  live in `Survivor.DefenseStats` (one place, read by the UI and the tests).
- R6: Undying fires at most once per run, also with level-ups pending or several hits in one step; the run still ends
  (frenzy), the stake is booked once, and the payout counts the time after the revive like any other time.
- R7: Balance with seeded bots (200 seeds each, on the difficulty of feature 145 and the payout curve of feature 161):
  a new "passive-first" bot's median survival time is within +-20% of a "weapon-first" bot's; the best bot's mean
  return per staked coin rises by at most 5 points against the baseline before this feature; every run of every bot
  still ends before 30:00.
- R8: HUD: three rows of at most 5 icons (attacks bottom, then passive effects, then upgrades), no overlap with the
  level text. Each level-up card shows its group as a small coloured corner icon and the slots left in it (e.g. 3/5)
  when the item is new; no extra sentences (ui-rules).
- R9: Every new effect is a short animation, no text: venom tints poisoned monsters green, bramble widens the thorns
  aura, retribution and revenge draw a ring in their colour, overgrowth tints the barrier bubble green, frost aura a
  faint ring at its radius, undying a gold burst and a tower flash.
- R10: Same seed and same picks replay the same run (no randomness outside `run.random`).

## Non-goals
- Payouts, bet targets, cash out: feature 161. Difficulty and the enemy cap: feature 145.
- No new weapons or monsters; no change to the numbers of the existing 25 items.
- No talent tree or build presets: the build comes from the card picks.

## Design
- `Core/Minigames/Survivor.lua` (changed, pure):
  - `ITEMS`: `kind` regrouped, 10 rows added, `requires` on every upgrade; `Survivor.MAXIMUM` per group;
    `WEAPON_KEYS` keeps meaning "attacks in fire order" (built from `kind == "active"`).
  - `Offer`: counts owned items per group, skips full groups' new items and upgrades whose `requires` is not owned;
    fallback is `{ key = "heal" }`, which `Choose` turns into +25 health without touching `items`.
  - `DefenseStats`: new fields (venom dps, bramble reach, siphon share, bulwark capacity/pause/refill, retribution
    factor, overgrowth cap, revenge damage/threshold, laststand, frost aura radius/slow, undying health share).
  - `moveEnemies`: bramble reach, venom apply, siphon heal, frost aura slow, laststand reduction, damage order
    barrier -> overgrowth -> health, revenge charge; blasts (retribution, revenge) run after the enemy loop on the kept
    list. Enemy fields `poison`, `poisonDps`; poison ticks in the same pass.
  - `step`: overgrowth overflow from regen/leech/siphon, laststand healing factor, undying before the `lost` branch.
    Run fields `overgrowth`, `revengeCharge`, `undyingUsed`, `invulnerable`. Events `revenge`, `revive`, `blast`
    with weapon key `retribution`.
- `UI/SurvivorArena.lua` (changed): `ITEM_TEXT` rows, three icon rows, group corner + slots on cards, R9 effects.
- `Locales/enUS.lua`, `Locales/deDE.lua`: 20 item strings + 3 group names (tooltips of the corner icon).
- `tests/test_survivor.lua` (changed): R1-R6, R10; `tests/test_survivor_balance.lua` (new, registered in
  `tests/run.lua`): the bots and R7.
- Data shape: none stored (runs live in memory; the pending mark is feature 161's). Message shape: none.

## Tasks
- [x] T1 (S): balance bots ("passive-first", "weapon-first" next to first/last/second) and a baseline in
  `evidence/baseline.txt`: median time and mean return per stake per bot, on today's rules. Verify: file + log.
- [x] T2 (M): groups, caps, `requires`, heal fallback (R1-R4). Rerun the bots -> `evidence/after-groups.txt`.
  Verify: tests "every upgrade is gated, nothing else is", "at most five per group", "the heal fallback adds no item",
  replaced six-weapon test.
- [x] T3 (M): venom, bramble, siphon. Verify: standoff tests.
- [x] T4 (M): bulwark, retribution, overgrowth (damage order barrier -> overgrowth -> health). Verify: standoff tests.
- [x] T5 (M): revenge, last stand, frost aura. Verify: standoff tests (charge at 30, threshold 40%, slow radius).
- [x] T6 (S): undying (R6). Verify: tests incl. pending level-ups, two lethal hits in one step, replay.
- [x] T7 (M): balance pass to R7, final numbers table logged. Verify: `evidence/after.txt` + R7 assertions.
- [x] T8 (M): UI: three rows, card corner + slots, texts enUS/deDE, R9 effects. Verify: test_load overlap test, then
  deploy and in-game QA by the user.
- [x] T9 (S): README, CHANGELOG, doc.md; deploy dev build. Verify: read; in-game by the user.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the vitality fallback adds a sixth passive effect under the cap -> heal fallback (R4). Pinned by: T2.
2. RF2: undying with pending level-ups or two lethal hits in one step -> one revive, never after `finished`. Pinned by: T6.
3. RF3: retribution/revenge blasts kill monsters while `moveEnemies` iterates -> blasts after the loop; kills and xp
   counted once. Pinned by: T4/T5.
4. RF4: siphon + leech + regen + overgrowth make a tower that outlives the frenzy -> R7 bots, every run ends. Pinned by: T7.
5. RF5: all groups full and everything maxed, or one group full with 3 unowned items open -> never an empty or
   duplicate card. Pinned by: T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged; each client simulates its own run, the board carries seconds only.
- [x] Stored data: unchanged; run state is in memory.
- [x] Trust model: n/a, no peer data.
- [x] Localization: keys in code only; names, texts and group names through `Text[...]` in enUS and deDE.
- [x] Load order: n/a, no new shipped files (the balance test is tests only).
- [x] Packaging: n/a.
- [x] UI layout: three rows of 5 icons (y 6 / 24 / 42 from the bottom right), card corner colour + slots; icons hidden while the hint shows.
- [x] 3D models: n/a.
- [x] Tests: test_survivor (groups, gating, heal), test_survivor_abilities (R5, R6, R10), test_survivor_balance (R7), test_games_ui (R8).
- [x] Docs: README (Survivor abilities and groups), CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: "plan 10 new abilities that help with a passive build in tower survivor". Read as: abilities for a
  defensive tower that kills by contact (thorns/deflect/barrier/heals).
- 2026-12-16: one feature folder for all ten (shared offer change, caps and balance pass); each family is a task.
- 2026-12-16: user: gating yes, "check also more gating for other abilities", then "make it senseful".
- 2026-12-16: user: "weapons + passive was meant as 'abilities that upgrade other abilities' 'active damaging
  abilities' 'passive effect abilities'", earlier "5 active 5 passive as a limit to make decision making in the build
  more specific". -> three groups (attack, upgrade, passive effect), 5 each. Gating follows from the groups: only
  upgrades are gated, by what they upgrade (replaces the earlier gates on revenge, last stand and undying).
- 2026-12-16: the new abilities split into 6 upgrades and 4 passive effects (table above).
- 2026-12-16: user: "only plan". No code before the user says to build.
- 2026-12-16: the bet question (undying in staked runs) is gone: feature 161 makes every run endless with a payout by
  time, so undying is in every run and R7 measures what it adds to the return.
- 2026-12-16: order 145 (difficulty, enemy cap) -> 161 (payout) -> 138: the bots here measure on the final curve.

- 2026-12-17: user: "next big block of feature as one": built together with 161, no stop in between.
- 2026-12-17: DEVIATION: revenge has no push. With the 15 px push (even at most one shockwave every 2 s) a
  weapon-first bot with cleave + nova + revenge held every monster off the tower and ran to the 30:00 limit (seed 3,
  hp 72 at 30:00); the same run without the push ends at 14:14. Revenge also fires at most once a second
  (`REVENGE_COOLDOWN = 1`, a flood of damage cannot chain it).
- 2026-12-17: DEVIATION: the balance test runs 40 seeds per bot (5 bots, about 10 s); the 200-seed numbers come from
  `tools/survivor_balance.lua` into evidence/. The bots live in `tests/survivor_bots.lua` (shared by test and tool).
- 2026-12-17: DEVIATION (R7, first clause NOT met): the passive-first bot's median is 0:32 against weapon-first's 1:19
  (200 seeds). A bot that fills passive effects before attacks falls in the first minute, before any new ability can
  matter; opening with nova + cleave and then going passive (three variants) still falls at 0:35. Early survival is
  decided by attacks and by the numbers of the existing 25 items, which this feature must not change (non-goal). The
  other R7 clauses hold: every run of every bot ends (longest 18:37 at 200 seeds), the best return per stake went from
  0.999 to 0.947 (200 seeds; 0.952 -> 0.964 at 40 seeds, +1.2 points). Needs a user decision (open question Q1).
- 2026-12-17: numbers unchanged from the table above except revenge (no push, 1 s cooldown). Siphon counts the damage
  actually dealt (not overkill). Bulwark alone is no barrier (it upgrades one). Undying is checked after regeneration,
  before the level-ups of the same step; a pending level-up does not stop it.
- 2026-12-17: the heal card uses `Spell_Holy_FlashHeal` (vitality keeps `Spell_Holy_Heal`), no group corner.

## Open questions
- Q1 (needs: user): R7's parity clause (passive-first within +-20% of weapon-first) is not reachable without changing
  existing numbers. Options: (a) accept as is: a defensive build is a late-game build that needs 2-3 attacks first;
  (b) make thorns/armor stronger early (changes existing items, a non-goal today); (c) give every run a small base
  thorns or a starting passive.
