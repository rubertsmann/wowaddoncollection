# 189 Survivor paths for ten abilities: spec

- Status: in-progress
- Created: 2026-12-20
- Target version: <x.y.z> (ships with or after 188)
- Owner: claude, designs agreed with the user one ability at a time
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | needs [188](../188-survivor-path-menu-for-every-ability/spec.md)

## Goal
Give ten more Survivor abilities two split paths each. Every path changes how its ability plays, not how strong it is.
Each one goes through the 188 path menu.

## Requirements
- R1: Each of the ten abilities in the task list has exactly two paths, written as `item.paths` in
  `survivor/src/rules/data.ts`. The rules for each path live in `rules.ts`. Each path has a name and a description in
  `PATH_TEXT`, a German line in `Locales/deDE.lua`, and a per-level line in `PATH_SUMMARY`
  (`tools/survivor_skills_page.lua`).
- R2: A path is a sidegrade (188 D1). Over the seeded bot runs, an ability with either path stays within ±15% of the
  plain ability's damage per second or survival seconds. The test records both numbers.
- R3: The two paths of one ability play differently from each other: a different shape, target choice, timing or
  trade-off. One path must never be just "+X%" of the other.
- R4: A new effect gets a visible cue in the Play tab first, then in the WoW arena: icons and particles, no text
  (docs/ui-rules.md).
- R5: Run lengths stay in the 188 band. With every path in play, the longest seeded bot run stays under the "every run
  ends" bound in `tests/test_survivor.lua`.
- R6: Each ability is designed in a dialog with the user before any code is written (task "design" step). The agreed
  numbers go under Decisions.

## Non-goals
- No change to the path menu itself (that is 188).
- No third path per ability. No paths for the other abilities yet: they come in a later set.
- No balance pass on the base abilities, except where a path needs it (logged as DEVIATION).

## Design
The work goes one ability at a time. Each task has four steps:
1. **Design:** the design below is complete (mechanics, numbers, hook, tests, cue). The dialog with the user confirms or
   changes it: names, feel, numbers. Changes are written into the design and under Decisions before any code.
2. **Rules:** in `data.ts`/`rules.ts`, with a test in `tests/test_survivor_paths.lua` per path (effect plus sidegrade
   numbers). Then re-record the goldens.
3. **Browser:** the Play tab cue and the skills page (`PATH_SUMMARY`), checked in Chrome.
4. **QA:** stop for the user's browser QA, then go on to the next ability.

The WoW arena cues for all ten come in one pass at the end (T11), once every path is confirmed in the browser. This
follows 188: test in the browser first, then move to WoW.

### Designs (one per task; each is complete enough to build, and the dialog confirms it)
The base numbers are from `survivor/src/rules/data.ts` and `rules.ts` as of 188. **Parity** compares damage at level 1
and at the maximum level against the plain ability. It is a target that the bot runs check (R2), not a promise.
Every new spawn (shard, bounce, fork, zone, orbit) carries a flag and never spawns again. This is the RF1 cap.

| Path | Mechanic | Numbers | Parity |
|---|---|---|---|
| **T1 Arrows** (confirmed 2026-12-20): max 5; dmg 5+2/lv, cd 1.3·0.92^(lv-1), count 2+lv, spread 0.6 rad, speed 280, life 0.8 (about 220 px) | | | |
| Arrows - Splinter | Half the arrows (rounded up). Every arrow that hits bursts into shards that fly to the nearest other monsters. | 2 shards per hit at 50% damage, 60 px reach; shards carry the arrow's element; flag `shard`, a shard never splinters. | Pack: lv 1: 2 x (1 + 1) = 4 vs plain 3 (1.33x); lv 5: 4 x 2 = 8 vs 7 (1.14x). One monster: about 0.6x. Cue: sparks out of the hit. |
| Arrows - Longshot | The fan closes into a tight line aimed at the farthest monster in range. | Spread 0.1 rad, life x1.6 (about 360 px), pierce +1, 75% damage; each hit stops the monster for 0.15 s, refreshed and never added (counts as a root for SLOW_FLOOR). | Reach and lines in exchange for width: 0.75x per hit, more hits on lined-up monsters. Cue: longer, thinner arrow streaks. |
| **T2 Fire bolt** (confirmed 2026-12-20): dmg 10+3/lv, cd 0.8·0.9^(lv-1), count 1+⌊lv/2⌋ | | | |
| Fire bolt - Ricochet | Bolts hit softer, but each bolt bounces once to the nearest monster it has not hit. | 65% damage; one bounce within 70 px for 65%; flag `bounced`. | Pack: 2 x 0.65 = 1.3x; one monster: 0.65x. Cue: a short spark arc between the two targets. |
| Fire bolt - Overcharge | Fires 20% slower. Every 4th volley is a big bolt. | Cooldown x1.2; big bolt: 2.5x damage, 1.6x size, 24 px explosion; a volley counter in the run. | One monster: (3 + 2.5) / 1.2 / 4 = 1.15x, plus the explosion in a pack. Cue: the bolt glows brighter as the 4th volley comes. |
| **T3 Cleave** (confirmed 2026-12-20): dmg 9+5/lv, cd 1.5·0.9^(lv-1), radius 36+5lv, push 10 | | | |
| Cleave - Whirlwind | No push. Two hits per swing, 0.25 s apart. | 55% each. | 1.1x damage, but monsters stay on the tower (more contact damage). Cue: two quick sweeps. |
| Cleave - Shockwave | Pushes twice as far. The push runs out as a ring that pushes without damage. | 70% damage; push 20; ring out to 1.6x radius over 0.3 s, once per monster. | 0.7x damage for space. Watched by the run-length bound (R5), the 188 stall lesson. Cue: a widening ring. |
| **T4 Frost nova**: dmg 5+4/lv, cd 4.5·0.9^(lv-1), radius 70+10lv, slow 0.45 for 2 s | | | |
| Frost nova - Permafrost | Half damage. Leaves an ice ring on its edge for 2 s; crossing it slows. | Band of radius ±8 px. Slow 0.45 for 1 s through `enemy.slow`, so SLOW_FLOOR holds. One ring at a time. | 0.5x damage for control at range. |
| Frost nova - Shatter | No slow. Monsters already slowed or chilled, or inside the frost aura, take double. | 2x damage on them. | 1x alone (only the slow is lost), up to 2x with ice lance, the frost element or frost aura. A build-around path. |
| **T5 Chain lightning**: dmg 7+3/lv, cd 2·0.92^(lv-1), jumps 2+lv, jump 60 px | | | |
| Lightning - Fork | Every hit jumps to the 2 nearest monsters it has not hit. | 50% damage per hit, jump 45 px; total hits capped at 2x the plain jumps. | Up to 2 x count x 0.5 = 1x in a crowd; less when spread. It clears packs. |
| Lightning - Overload | Half the jumps (rounded up). Each jump hits harder than the one before. | x1.4 per jump: 1, 1.4, 1.96, 2.74. | Lv 1: 2 hits = 2.4 (plain 3). Lv 5: 4 hits = 7.1 (plain 7). Hits the big monsters. |
| **T6 Fireball** (confirmed 2026-12-20): dmg 8+4/lv, cd 2.2·0.9^(lv-1), count 1+⌊(lv-1)/2⌋, splash 30+4lv; hit 1x + explosion 0.6x | | | |
| Fireball - Napalm | Smaller explosion. Leaves burning ground. | Splash 0.6x. Ground: the same radius for 3 s, 30% of the hit every 0.5 s; at most 3 patches (the oldest goes). Flag `zone`. | Up to 0.6 + 1.8 = 2.4x on monsters that stay, about 1x on runners. |
| Fireball - Flamesnake | Instead of a ball, a flame head flies to the nearest monster and on to the arena edge in a wave, leaving short burning ground. No explosion. | Sway ±18 px, one wave per 60 px, 200 px/s. Each monster it touches: 70% of the hit, once. Trail: a segment every 12 px, burns 1 s for 20% of the hit every 0.5 s; at most 40 segments alive, flag `trail` (never spawns again). Cooldown 1.2x; count/Volley = more snakes fanned out; Reach widens the trail. | About 1.1x per monster in its line vs plain 1 + 0.6 splash: good on lines, weaker on clumps. Cue: a wavy orange line of flickering embers. |
| **T7 Throwing axe**: dmg 8+4/lv, cd 2·0.92^(lv-1), count 1+⌊(lv-1)/2⌋, pierce all, boomerang | | | |
| Axe - Whirling | The axes circle the tower instead of flying out. | Orbit radius 55 px for 3 s, evenly spaced; one hit per monster per 0.5 s per axe. Ends with the run or a rising (RF3). | Close-range guard: about 1.5x on monsters at the tower, 0 at range. |
| Axe - Cleaver | The axe does not come back. Twice the axes. | 2x count at 70% damage; life 1.2 s, no return. | 1.4x outward hits, no return hits (plain hits on the way back too). About 1x. |
| **T8 Thorns**: 5/lv contact damage per second | | | |
| Thorns - Despair | Half the thorn damage. Touching monsters are weakened. | 50% thorns; weaken: 20% less damage for 3 s, refreshed and never added (RF2). Venom and siphon still work at 50%. | Damage 0.5x, damage taken about 0.8x while swarmed. A defence path. |
| Thorns - Ironbark | No damage over time. Each hit taken bursts thorns at the attacker. | 3x thorns-per-second per hit, at most once per attacker per 0.5 s; venom applies on the burst. | 1x against a monster hitting every second, more against a swarm of fast hitters. |
| **T9 Barrier**: shield 15/lv (+5 bulwark), refills 20/s after 3 s | | | |
| Barrier - Mirror | A smaller shield. Every hit it absorbs is reflected. | Shield 0.6x; 50% of the absorbed damage hits the attacker (no deflect stacking: it reflects what the shield took). | Less soak, adds damage. |
| Barrier - Layered | Charges instead of points. Each charge blocks a whole hit. | 2+⌊lv/2⌋ charges (2-4), +1 with bulwark. One charge back every pause (3 s, haste-scaled). Retribution: each broken charge bursts for shield/charges. | Better against big hits (bosses), worse against many small ones. |
| **T10 Revenge**: 12/lv damage around the tower (60 px) per 30 damage taken, at most once a second | | | |
| Revenge - Wrath | The strike grows while it waits. | +10% per second since the last strike, up to 3x. | Rare strikes hit hard. About 1x when hit steadily, up to 3x after a calm spell. |
| Revenge - Retaliate | No ring. Homing bolts fly at the monsters that hit the tower. | lv+1 bolts at the last distinct attackers, 1.2x revenge damage each, flag `retaliate` (volley does not add bolts). | Single-target vs area: about 1x against a few hitters, less against a crowd. |

**Cues** (Play tab first, the WoW arena in T11; icons and particles, no text):
- Shards and bounces: small copies of the projectile.
- Stagger: a white flash.
- Big bolt: a larger glow.
- Whirlwind: a double arc.
- Shockwave: an expanding ring.
- Ice ring: a pale band.
- Shatter: an ice burst.
- Fork: branching zaps.
- Overload: a brighter zap per jump.
- Napalm: an orange patch that fades.
- Meteor: a target marker, then a falling streak.
- Whirling: axes orbiting.
- Cleaver: two axes.
- Weaken: a purple tint.
- Ironbark: a spike burst.
- Mirror: a blue bolt back.
- Layered: charge pips on the tower.
- Wrath: a growing glow on the tower.
- Retaliate: red homing bolts.

**Tests per path** (`tests/test_survivor_paths.lua`), each on a fixed seed with a hand-built run:
1. The effect happens (for example, a bounce hits a second monster at 60%).
2. The cap holds: no shard from a shard, fork hits ≤ 2x jumps, napalm ≤ 3 patches, the stagger is never added, the
   weaken is never added.
3. Combined with the matching element or upgrade (storm with Fork, volley with Ricochet or Splinter, bulwark with Layered, venom
   with Ironbark).
4. Parity: the bot runs with the path forced, median damage per second within ±15% of plain, or a logged reason
   (R2).
5. Every level line of `PATH_SUMMARY` builds (RF4).

Files touched by every task: `survivor/src/rules/{data,types,rules}.ts`, `survivor/src/web/play.ts` (cues),
`UI/SurvivorArena.lua` (`PATH_TEXT`), `Locales/deDE.lua`, `tools/survivor_skills_page.lua` (`PATH_SUMMARY`),
`tests/test_survivor_paths.lua`, `tests/fixtures/survivor_golden.lua`.
- Data shape change: `item.paths` on ten more items; new path keys in `run.paths`. Runs are not stored, so no
  migration.
- Message shape change: none.

## Tasks
Each ability task is done when all four steps are done: design agreed, rules plus tests green, browser checked, user QA.
- [ ] T1 (M): Arrows: Splinter / Longshot (design confirmed). Verify: `test_survivor_paths` arrows tests (shards never splinter, stop never stacks), Play tab sparks and streaks.
- [ ] T2 (M): Fire bolt: Ricochet / Overcharge (design confirmed). Verify: bolt path tests, Play tab bounce and big bolt.
- [ ] T3 (M): Cleave: Whirlwind / Shockwave (design confirmed). Verify: cleave path tests, ring push in the Play tab.
- [ ] T4 (M): Frost nova: Permafrost / Shatter. Verify: nova path tests (SLOW_FLOOR still holds), ice ring.
- [ ] T5 (M): Chain lightning: Fork / Overload. Verify: lightning path tests (no endless split), forked arcs.
- [x] T6 (L): Fireball: Napalm / Flamesnake (confirmed; browser built and checked, WoW cue comes with T11). Verify: fireball path tests (napalm patches cap at 3 and end, snake trail cap 40, snake hits each monster once, trail never spawns again), effects.
- [ ] T7 (L): Throwing axe: Whirling / Cleaver. Verify: axe path tests (orbit ends, no return), effects.
- [ ] T8 (M): Thorns: Despair / Ironbark. Verify: thorns path tests (weaken stacks once), effects.
- [ ] T9 (M): Barrier: Mirror / Layered. Verify: barrier path tests (with bulwark/retribution), charge pips.
- [ ] T10 (M): Revenge: Wrath / Retaliate. Verify: revenge path tests (cap 3x, bolts aim at the attackers).
- [ ] T11 (L): WoW arena cues for all twenty paths, deploy, and `verify.md` in-game steps. **STOP: user in game.**
- [ ] T12 (S): Docs: README, CHANGELOG, doc.md, and the skills page artifact (with the user's OK, since it is public).

## Review Focus (failure modes a happy-path test would miss)
1. RF1: A path combined with an element or an upgrade, for example Arrows - Splinter + volley + an element on the shards, or Fork + storm.
   Risk: a multiplying chain with no end. Expected: every spawn has a fixed cap. Pinned by T1, T5.
2. RF2: A path that slows or roots stacks with frost aura, chill or bramble. Expected: SLOW_FLOOR holds and roots stay
   roots. Pinned by T4, T8.
3. RF3: A ground zone or orbit still running when the run ends or the tower rises (undying). Expected: it ends
   cleanly and the goldens stay the same. Pinned by T6, T7.
4. RF4: A path picked on a level-1 ability that later reaches its maximum. Expected: every level line still holds.
   Pinned by every task (a per-level test).
5. RF5: The web build drifts from the Lua build on a new effect. Expected: `npm test` stays in tolerance. Pinned by
   every task.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged. Survivor runs are local; scores are synced as before.
- [x] Stored data: none. Paths live in the run only.
- [x] Trust model: n/a, no peer data.
- [ ] Localization: `PATH_TEXT` uses `Text[...]`; each task adds its deDE lines.
- [x] Load order: no new files expected.
- [x] Packaging: n/a. `survivor/` and `features/` stay out of the zip as before.
- [ ] UI layout: the cues are particles and shapes in the arena; no new frames expected (T11 checks the layout test).
- [x] 3D models: n/a.
- [ ] Tests: `tests/test_survivor_paths.lua`, per path: the effect, the sidegrade numbers, and the caps from RF1-RF3.
- [ ] Docs: README, CHANGELOG, doc.md (T12).

## Decisions (user answers and design choices, newest last)
- 2026-12-20: The ten abilities: 7 attacks (arrows, bolt, cleave, nova, lightning, fireball, axe) and 3 passives
  (thorns: "thorns of despair" was the user's own example; barrier; revenge). Volley was first in the list, see below. The proposals are starting points for the dialogs.
- 2026-12-20: Each design is written in full here (numbers from the code, parity targets, caps). The dialog confirms
  it, and code starts only after that.
- 2026-12-20: Design comes before code for each ability. The work is browser first and WoW at the end (T11), as in 188.
- 2026-12-20: The new-path skill (`guildgames-survivor-new-path`) comes before the dialogs; each dialog follows it.
- 2026-12-20 (user): Split paths only change one skill directly (an attack or a passive). General upgrades that act on
  many skills (volley, penetration, reach, haste, might) stay general and get no paths. Volley leaves the ten; Arrows
  takes its place as T1 and gets the "splitter bombs" idea.
- 2026-12-20 (user): T1 Arrows confirmed as written: Splinter (half the arrows, 2 shards per hit at 50%, 60 px, shards
  carry the element and never splinter) and Longshot (tight line at the farthest monster, 1.6x range, +1 pierce, 75%
  damage, 0.15 s stop on hit that never adds up).
- 2026-12-20 (user): T2 Fire bolt confirmed: Ricochet (65% damage, one bounce within 70 px for 65%) and Overcharge (cooldown x1.2, every 4th volley a big bolt: 2.5x, 1.6x size, 24 px explosion). The written numbers were tightened first: old Ricochet was 1.6x at level 1.
- 2026-12-20 (user): T3 Cleave confirmed: Whirlwind (no push, two hits 0.25 s apart at 55% each) and Shockwave (70% damage, push 20, a push-only ring out to 1.6x radius).
- 2026-12-20 (user): T6 Fireball confirmed, out of order (the user asked for it): Napalm as written, and Flamesnake (the user's own idea) instead of Meteor, which was too close to Smite and Starfall. Flamesnake: a wavy flame head to the arena edge, 70% once per monster, 1 s burning trail at 20% every 0.5 s (at most 40 segments), cooldown 1.2x.

## Open questions
- On hold (user, 2026-12-20): no more design dialogs for now; 188 is finished first. T1-T3 are confirmed; T4-T10 are
  still proposals and need their dialog when the work resumes.
