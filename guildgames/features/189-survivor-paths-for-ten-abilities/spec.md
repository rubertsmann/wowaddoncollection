# 189 Survivor paths for ten abilities: spec

- Status: verifying
- Created: 2026-12-20
- Target version: 1.18.0, 1.21.0, 1.22.0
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
| **T1 Arrows (Multi-shot)** (redesigned 2026-12-21, plan only; replaces Splinter / Longshot): max 5; dmg 5+2/lv, cd 1.3·0.92^(lv-1), count 2+lv (+volley), spread 0.6 rad, speed 280, life 0.8 (about 220 px). Touched by might, haste, volley, penetration and every element (arcane: homing) | | | |
| Multi-shot - Rapid | Fires twice as often at reduced damage; same fan, same arrows. | Cooldown x0.5 (0.65 s lv 1, 0.47 s lv 5), damage 50% (user: reduce damage, not arrows), arrows and fan unchanged, volley as plain. | Same damage per second, twice the hits: elements and on-hit effects trigger twice as often; each hit is weak (armour-like toughness later hurts it). Target ±15% damage, measured. Cue: short quick arrow streaks with a faint trail. |
| Multi-shot - Needle | Thin needles hit softly and add a bleed stack; stacks have no cap and every new hit refreshes the whole bleed (user). | Hit 50%; each hit +1 stack; bleed 10% of the plain arrow hit per second per stack; the bleed lasts 3 s after the last hit, then all stacks end at once. Thorn-like ticks, no element (the element is on the needle hit only). Starting numbers: an uncapped stack grows with every hit, so 10% (not 20%) per stack, tuned by the bots. | Grows without limit on long-lived monsters (bears, later bosses) kept under fire; weak on small monsters that die first and on spread packs. Watched for runaway damage in the bot runs. Target ±15% damage, measured. Cue: thin red needles; red drops falling from bleeding monsters, more drops the more stacks. |
| **T2 Fire bolt** (redesigned 2026-12-21, plan only; replaces Ricochet / Overcharge): max 5; dmg 10+3/lv, cd 0.8·0.9^(lv-1), count 1+⌊lv/2⌋ (+volley), nearest aim, 240 px/s for 0.9 s (about 215 px). Touched by might, haste, volley, penetration and every element (arcane: homing) | | | |
| Fire bolt - Volcano | Bolts fly as plain but softer; every 10th fire bolt kill raises a volcano where that monster died, spitting small fireballs in a clockwise turning ring around itself. | Bolts 75%. Volcano 4 s; one fireball every 0.4 s, each leaving 30° further clockwise; 45 px flight, 50% of the bolt hit, applies the elements like a normal hit. At most 2 volcanoes (a 10th kill while 2 stand still resets the count). Only fire bolt kills count (user); kills by volcano fireballs do not (flag: a volcano never makes a volcano). Ends with the run and on undying. | Steady fire zones where monsters walk; weaker bolts and a slow start (10 kills). Target ±15% damage, measured. Cue: a small dark cone with a glowing top, orange fireballs leaving it in a turning circle. |
| Fire bolt - Ring | The bolts no longer fly out: they circle the tower as a ring; a bolt that hits is gone and a new one appears after the cooldown. | Ring holds the plain count + volley (1 lv 1, 3 lv 5), evenly spaced, radius 90 px (x reach; user), one lap per 1.2 s; 100% per hit; missing bolts return one per cooldown (haste speeds it). Penetration lets a ring bolt hit that many monsters before it is gone. | Always ready, never misses what reaches the ring; no range, and a gap inside the ring (monsters past it are not hit). Target ±15% survival, measured. Cue: orange bolts circling the tower, a small spark where a new one appears. |
| **T3 Cleave** (redesigned 2026-12-21, plan only; replaces Whirlwind / Shockwave): dmg 9+5/lv, cd 1.5·0.9^(lv-1), radius 36+5lv (x reach), push 10 to survivors. Touched by might, haste, reach and every element; volley does not act on it | | | |
| Cleave - Infinite | No swing: a blade runs nonstop along a fixed horizontal 8 (∞) centred on the tower, and the figure hurts like thorns: every monster touching the 8's band takes steady damage. | Lobes reach 1.4x the cleave radius (57 px lv 1, 85 px lv 5) left and right; band 12 px wide (x reach). Damage per second 80% of plain cleave's hit / cooldown (4.8/s lv 1; haste raises it), thorn-like ticks; the element on the ticks at the thorns rates (Claude's pick, as Prickly and Scorch). Push 3 px, at most every 0.5 s per monster. Starting numbers for the bot tuning. | Reaches far to the sides and never stops hurting; weak above and below the tower (the 8 never turns, user), barely any push. Target ±15% damage, measured. Cue: a glowing blade circling the ∞ with a fading trail along it. The blade is drawn only; the band is the hitbox. |
| Cleave - Knockout | Two heavy blocks swing one full circle around the tower; every hit knocks the monster away like a hockey puck: it slides far and slows down slowly. | 2 blocks per cast, volley adds one each (volley now acts on cleave). Each block hits each monster once per circle for 50% (two blocks = plain). Cooldown x1.5. Knockback 60 px through a new FORCES preset `knockout` with its own low friction (3 instead of FRICTION 15: about 1 s of glide instead of 0.2 s), a change to motion.ts with its own tests. No collisions: a sliding monster passes through others (user). | Space instead of damage: monsters spend seconds sliding off and walking back; slower swing, fewer hits on monsters at the tower. Watched by the run-length bound (R5), the 188 stall lesson. Target: survival ±15%, measured. Cue: two heavy grey blocks sweeping a circle, a short streak behind each sliding monster. |
| **T4 Frost nova** (redesigned 2026-12-21, plan only; replaces Permafrost / Shatter): max 4; dmg 5+4/lv, cd 4.5·0.9^(lv-1), radius 70+10lv (x reach), pulses on cooldown even with nothing in reach, slow 0.45 for 2 s (`nova` preset, SLOW_FLOOR). Touched by might, haste, reach and the elements | | | |
| Frost nova - Zero | The nova never pulses: its whole radius stays cold, and the slow grows the closer a monster gets to the tower. | Slow from 0.85 of speed at the edge to 0.4 (SLOW_FLOOR) at the tower, worked out again every step (a monster that leaves is free at once). Damage ticks every 0.5 s at 50% of plain damage per second (0.6/s at lv 1, 2.6/s at lv 4), carries the element at the thorns rates. New motion field kind `gradient` (a slow whose factor follows the distance to the tower; motion.ts change with its own tests). Stacks with the frost aura and chill but never below SLOW_FLOOR. Ends with the run and on undying. | Steady control where it matters, no gaps between pulses; half the damage and no lingering 2 s slow. Target: survival ±15%, measured. Cue: a pale blue disc, frostier toward the tower, crystals drifting inward. |
| Frost nova - Iced | The pulse no longer slows; it ices every monster it reaches for 2 s, and an iced monster is shoved by every projectile hit along the projectile's flight and slides far. | Pulse keeps full damage. Every monster in the pulse gets the 193 status `iced` for 2 s (refreshed by the next pulse, never added; user: a status on each monster, not ground, so it stays iced when it slides out of the radius). While iced every projectile hit, any ability, knocks the monster 15 px along the projectile's direction (user) with low friction (about 0.6 s glide); other knockbacks (cleave, quake, Knockout) glide further on iced monsters too. Motion reads `iced` for the lower friction (193), plus a `slip` impulse preset. Built on a new general function (user): a directional impulse, `Motion.Apply(key, enemy, scale, dx, dy)` pushes along (dx, dy) when given and away from the tower otherwise, so every later push can use a direction (motion.ts change with its own tests). Ends with the run and on undying. | Juggles the pack with many projectiles; no slow, so with few projectile abilities it holds less, and a side shot can push sideways. Watched by R5. Target: survival ±15%, measured. Cue: a glossy pale ice coat on each iced monster with a white glint, a short streak behind each sliding monster. |
| **T5 Chain lightning** (redesigned 2026-12-21, plan only; replaces Fork / Overload): max 5; dmg 7+3/lv, cd 2·0.92^(lv-1), hits 2+lv monsters, jump 60 px. Touched by might, haste, reach and every element (storm native) | | | |
| Chain lightning - Tesla | A charged field around the tower like thorns: every pulse zaps each monster inside, and each zap jumps on to nearby monsters, which jump on again (sub-jumps). | Field 40 px around the tower (x reach), a pulse every 0.5 s (x haste). Each zap 40% of the hit per second (2.8/s lv 1, 7.6/s lv 5). From each monster in the field the zap jumps to 1 + volley monsters within 30 px; each of those makes one sub-jump of its own to 1 + volley more (depth 2, user: "yes and subjumps"; the depth is my reading). Each monster hit once per pulse (the chain's own hit list, no loops). Element at the thorns rates. Ends with the run and on undying. | Steady damage on everything close and the packs at the tower; no range at all. Target: damage ±15%, measured. Cue: a crackling blue ring around the tower, short sparks between the monsters near it on each pulse. |
| Chain lightning - Surge | Slow, but one cast hits every monster in the arena once with full element effects. | Cooldown x3 (6.0 s lv 1, 4.3 s lv 5), 50% of the hit on every monster. Volley does nothing. Storm arcs from a surge never chain again (as Ice lance - Bite); frost slows keep SLOW_FLOOR. | An element on everything at once instead of speed and focus; weak against few monsters. Target: damage ±15%, measured (depends on the monster count). Cue: a pale flash across the arena, a small spark on every monster. |
| **T6 Fireball** (confirmed 2026-12-20): dmg 8+4/lv, cd 2.2·0.9^(lv-1), count 1+⌊(lv-1)/2⌋, splash 30+4lv; hit 1x + explosion 0.6x | | | |
| Fireball - Napalm | Smaller explosion. Leaves burning ground. | Splash 0.6x. Ground: the same radius for 3 s, 30% of the hit every 0.5 s; at most 3 patches (the oldest goes). Flag `zone`. | Up to 0.6 + 1.8 = 2.4x on monsters that stay, about 1x on runners. |
| Fireball - Flamesnake | Instead of a ball, a flame head flies to the nearest monster and on to the arena edge in a wave, leaving short burning ground. No explosion. | Sway ±18 px, one wave per 60 px, 200 px/s. Each monster it touches: 70% of the hit, once. Trail: a segment every 12 px, burns 1 s for 20% of the hit every 0.5 s; at most 40 segments alive, flag `trail` (never spawns again). Cooldown 1.2x; count/Volley = more snakes fanned out; Reach widens the trail. | About 1.1x per monster in its line vs plain 1 + 0.6 splash: good on lines, weaker on clumps. Cue: a wavy orange line of flickering embers. |
| **T7 Throwing axe** (redesigned 2026-12-21, replaces Whirling / Cleaver): dmg 8+4/lv, cd 2·0.92^(lv-1), count 1+⌊(lv-1)/2⌋, pierce all, boomerang (a monster in the line is hit out and back) | | | |
| Axe - Dog | The axe becomes a harmless bone; a dog slides out after each bone along its path, out and back, and knocks away every monster it touches. | Bone: no damage, same flight as the axe. Dog: 12 px wide, about 0.2 s behind the bone; hits each monster once per throw for 100% of the axe hit (carries the element) and knocks it 40 px away from the tower through a new FORCES impulse preset `dog` (existing kind, no motion.ts change). Volley adds a bone and a dog. | Space instead of the second hit: the line is shoved off the tower every throw, but a knocked monster has left the line, so the return hit of plain is lost. Watched by R5. Target: survival ±15%, measured. Cue: a small dog shape skidding after a spinning bone, a puff on each knock. |
| Axe - Bouncy | The axe flies at the nearest monster, then hops on to the nearest monster it has not hit yet, up to 10, and flies back to the tower; every monster it hit is dragged to the last one hit, so the pack stacks there. | 50% of the axe hit per monster (carries the element), each monster once per axe. Hop range 70 px (x reach) at 400 px/s; the chain ends early when nothing is in range. On the way back the hit monsters slide to the last-hit monster (user: across the axe's path, not toward the tower) through a new motion kind `drag` (impulse toward a point, low friction, stops at the point; motion.ts change with its own tests). Dragged monsters never push or hit others. Flag: a chain keeps its own hit list and never spawns anything. Volley adds axes, each with its own chain. | Spread and a clump for area attacks (Cleave, Smite, Fireball, Starfall) instead of the line and the return hits, half damage per hit. Watched by R5. Target: damage ±15%, measured. Cue: short arcs from monster to monster, then a line from each hooked monster to the last one while they are dragged in. |
| **T8 Thorns** (confirmed 2026-12-20): max 5; 5/lv contact damage per second x might. Touched by might, siphon, the elements (arcane: +10 px ring). The venom spikes and bramble ring upgrades are removed and become these two paths | | | |
| Thorns - Venom | Thorn hits poison. When a poisoned monster dies, its poison jumps to the nearest monster within 40 px. | Thorns 40% (2/lv). Poison 3/lv per second x might for 3 s (VENOM_SECONDS), refreshed, never added. The jump carries the rest of the poison once; flag `jumped`: a jumped poison never jumps again. Deflect no longer poisons (thorns only). Siphon heals from the poison too. | Lv 1: 2 + 3 = 5 per second while touching (plain 5); lv 5: 10 + 15 = 25. More on monsters pushed off the tower and on packs (the jump). Target ±15%, measured by the bot runs. |
| Thorns - Bramble | The thorns reach out to a ring beyond the tower; a monster entering it is rooted once. | Thorns 60% (3/lv). Ring 10/lv px beyond the tower (x reach, +10 with arcane). Root 0.3/lv s (1.5 s at lv 5), once per monster (`rooted`); a root is a root, not a slow (SLOW_FLOOR untouched). | 0.6x damage per second, but hits start earlier and roots keep monsters off the tower. Target: damage or survival within ±15% of plain. |
| **T9 Barrier** (confirmed 2026-12-20): max 5; shield 15/lv, refills 20/s after 3 s without damage (haste shortens the pause and speeds the refill). The bulwark and retribution upgrades are removed and become these two paths | | | |
| Barrier - Bulwark | A smaller shield that comes back fast; the hit that breaks it is blocked whole (from Layered). | Shield 10/lv (50 at lv 5). Refill starts after 1.5 s at 40/s (haste-scaled). The breaking hit never spills over to health: at most once per refill (the shield must fill again before it blocks a whole hit again). Picking the path fills the shield. | Less soak per fill, but faster back and no spill-over: better against steady small hits, a little worse against one burst. Target: survival within ±15% of plain. |
| Barrier - Retribution | The shield hits back: 25% of the damage it absorbs goes to the attacker (from Mirror), and when it breaks it explodes. | Reflect 25% of what the shield took (no deflect stacking). Break: 1x the full shield in 55 px (x reach, x might): 15 at lv 1, 75 at lv 5. After a break the refill waits 4.5 s instead of 3 s. | Adds damage, takes some defence (the long wait). Target: survival at least 0.85x of plain, damage added. |
| **T10 Revenge**: 12/lv damage around the tower (60 px) per 30 damage taken, at most once a second | | | |
| Revenge - Wrath | The strike grows while it waits. | +10% per second since the last strike, up to 3x. | Rare strikes hit hard. About 1x when hit steadily, up to 3x after a calm spell. |
| **T13 Shadow bolt** (confirmed 2026-12-20): max 5; dmg 14+6/lv, cd 2.4·0.9^(lv-1), count 1, pierce 2+⌊lv/2⌋, speed 120, life 2.2, hitbox 9. Touched by might, haste, volley, penetration, shadow and arcane element; reach does nothing to it yet | | | |
| Shadow bolt - Imps | The bolt stops in the first monster it hits (no pierce; penetration does not act on it). Every monster a shadow bolt kills leaves an imp that runs to the nearest monster and blows up on contact. | Imp: 90 px/s, explodes for 60% of the bolt's hit in 25 px (reach widens it), fades after 3 s without a target. At most 6 imps alive (a new one replaces the oldest). Flag `imp`: an imp's kill never makes an imp. Volley still adds bolts. Ends with the run and on undying. | Lv 1 plain: up to 3 x 14 in a line; Imps: 14 + 8.4 per kill in a 25 px circle. Strong on swarms of weak monsters, weaker on lines and bosses. Target ±15%, measured by the bot runs. |
| Shadow bolt - Void | Every 10th shadow bolt kill opens a black hole where that monster died. For 2 s it pulls in every monster within 90 px and damages those inside its core. | Pull 60 px/s (bosses half), never past the centre and never into the tower; core 25 px; 50% of the bolt's hit every 0.5 s (up to 4 ticks). Reach widens pull and core. One hole at a time: kills keep counting while it is open, but no new hole opens. Cooldown x1.25, pierce -1. Only shadow bolt kills count. Ends with the run and on undying. The pull is movement, not a slow (SLOW_FLOOR untouched). | 0.8x bolt rate and fewer pass-throughs, in exchange for a hole every ~10 kills that deals up to 2x the hit to everything in its core and gathers monsters for area attacks. Target ±15%, measured. |
| Revenge - Retaliate | No ring. Homing bolts fly at the monsters that hit the tower. | lv+1 bolts at the last distinct attackers, 1.2x revenge damage each, flag `retaliate` (volley does not add bolts). | Single-target vs area: about 1x against a few hitters, less against a crowd. |
| **T14 Starfall** (confirmed 2026-12-21): max 5; dmg 6+3/lv, cd 3.2·0.92^(lv-1), stars 2+lv (+volley) on random monsters, each a blast of 18 px (x reach). Touched by might, haste, volley, reach and every element | | | |
| Starfall - Prickly | A star hits only its target and sticks in it; for 3 s the stuck star pricks every other monster touching the carrier, like thorns on the monster. | Star 80% of the hit, no blast (reach no longer acts). Stuck star 3 s, 40% of the plain hit per second to monsters within 15 px of the carrier's edge (never the carrier), thorn-like ticks that carry Starfall's element at the thorns rates. One star per monster, refreshed, never added; it never moves to another monster, ends with its carrier, the run and on undying. Volley adds stars, so carriers. | Lv 1: 4.8 + 2.4/s per neighbour for 3 s. Strong in packs, weak on lone monsters. Target ±15%, measured. Cue: a small star on the carrier, short sparks to the monsters it pricks. |
| Starfall - Highlight | Every monster a star hits is marked with a glowing orb: it takes more damage from every other source. | Starfall's own hits 50%. Mark +8% damage taken per starfall level x might (40% at lv 5 without might) for 4 s, refreshed, never added; it does not boost starfall's own hits (no feedback). | A support path: little damage of its own, more for the whole build. Target ±15% of plain run damage, measured. Cue: a violet orb over each marked monster, fading in its last second. |
| **T15 Smite** (confirmed 2026-12-21, plan only): max 5; dmg 10+5/lv, cd 2·0.92^(lv-1), strikes 1+⌊lv/2⌋ (+volley) on random monsters, blast 22+3lv px (x reach). Touched by might, haste, volley, reach and every element | | | |
| Smite - Banish | A slow single strike that kills the monster with the most health outright, whatever its health (bosses too, once they exist). | Cooldown x3 (6 s at lv 1, 4.3 s at lv 5). One strike: the level strikes are gone, only volley adds strikes (each at the next-toughest monster). No blast (reach no longer acts). Kill elements still trigger (earth quake, shadow drain), sized from the plain hit. | Deletes the toughest monster every cast; few casts, no area, useless on swarms. Target: health removed per second ±15% of plain, tuned by the cooldown factor. Cue: a white-gold pillar on the target, the monster shrinks into rising motes. |
| Smite - Scorch | A weak single strike that sets its target scorching until it dies; several monsters scorch at once. | Strike 40% (4 at lv 1, 12 at lv 5), no blast. Scorch 25% of the plain hit per second (2.5/s lv 1, 7.5/s lv 5), thorn-like ticks that carry Smite's element at the thorns rates, no end but death. Strike count unchanged; strikes prefer monsters not yet scorching. A second scorch keeps the stronger, never adds. Never spreads. | Damage that piles up on monsters that live long; weak first hit, no area, slow on fast-dying swarms. Target ±15%, measured; 40% / 25% are starting numbers for the bot tuning. Cue: an orange-red ring (not the fire burn colour) with rising embers on each scorching monster. |
| **T16 Ice lance** (confirmed 2026-12-21, plan only): max 5; dmg 6+3/lv, cd 1.4·0.92^(lv-1), lances 1+⌊lv/3⌋ (+volley), pierce 1+⌊lv/2⌋ (+penetration), 260 px/s for 1 s, slow 0.45 for 1.5 s (`icelance` preset, SLOW_FLOOR). Touched by might, haste, volley, penetration and every element (arcane: homing) | | | |
| Ice lance - Glacier | Where a lance hits its first monster, an ice block grows just in front of it on the tower side; monsters cannot walk through it, and it melts quickly. | Block 14 px radius (x reach), 18 px toward the tower from the hit monster, 1.5 s, shrinking as it melts; at most 4 (a new one replaces the oldest), flag: blocks never make blocks. When it forms it hits every monster inside it once for 50% of the lance hit (an area hit, carries the element); touching it later never hurts (user). Lance 70%, no slow. New motion field kind `wall` (motion.ts change with its own tests): walkers stop at its edge and wait (not a root, SLOW_FLOOR untouched), monsters inside when it forms walk out freely, knockback slides are not stopped. Ends with the run and on undying. | Holds monsters off the tower in short bursts; less damage, no slow. Watched by the run-length bound (R5) together with knockbacks. Target: survival ±15%, measured. Cue: a pale blue ice hexagon that shrinks and drips particles while it melts, a small burst when it forms. |
| Ice lance - Bite | The slow spreads in a chain: every monster touching a slowed monster is slowed too, then those touching them, and so on. | Touching: within 4 px edge to edge. Each monster joins a chain at most once (a flag, no loops), at most 6 + 2/lv monsters per chain (8 lv 1, 16 lv 5). Chained monsters get the `icelance` slow and low damage, 20% of the lance hit, and the lance's element is applied to each of them too (storm arcs from every chained monster, user's "lightning"); an arc never starts a chain. Lance 70%, stops in the first monster (no pierce, penetration does nothing). | Freezes bunched packs; less damage, no pass-throughs, little extra on spread monsters. Target ±15% survival or damage, measured. Cue: a quick icy spark jumping monster to monster, each reached monster tinted pale blue. |
| **T17 Throwing knives** (confirmed 2026-12-21, plan only): max 5; dmg 5+2/lv, cd 0.5·0.92^(lv-1), knives 1+⌊lv/2⌋ (+volley), spiral aim, 230 px/s for 0.8 s, 5 px, one monster each (+penetration). Touched by might, haste, volley, penetration and every element (arcane: homing) | | | |
| Throwing knives - Big | One big knife per throw at the nearest monster; it passes through monsters and stuns every one it hits. | 1 knife per throw, +1 per volley level. Damage = plain hit x the knives the level throws x 2.5, cooldown x2.5 (same damage per second). 3x size, passes through 3 (+penetration). Stun 0.5 s through a new FORCES `hold` preset `stun` (kind as bramble, no `once`); no immunity: a monster hit again is stunned again (stunlock accepted, user). | Big hits and stuns in a line; slow throw rate, the all-around spiral is gone. Watched by the run-length bound (R5) for stunlock stalls. Target ±15% damage, measured. Cue: a large silver knife with a short trail, small stars circling each stunned monster. |
| Throwing knives - Wind | Every knife hit opens a small whirlwind at the hit: it swirls nearby monsters in a circle toward its centre, then flings each one out around once with one big push. | Knives 70%. Whirlwind radius 50 px (x reach), swirl 0.5 s (turning and pulling in), then one throw per monster: a 50 px slide on low friction along the swirl (outward and sideways from the centre, so it may go toward the tower; user). The whirlwind does no damage and nothing more (user: "just one big push"). Caps: at most 3 whirlwinds open (a hit while 3 are open only does damage); a monster swirling or still sliding from a throw is not caught again; whirlwinds never open whirlwinds. New motion field kind `vortex` (swirl, then one impulse on close) in motion.ts with its own tests. Ends with the run and on undying. | Scatters packs all the time; less damage, and the scatter is not aimed (some monsters land nearer the tower). Watched by R5. Target ±15% survival, measured. Cue: a pale grey turning spiral that tightens, then bursts as a ring of gusts; a short streak behind each thrown monster. |
| **T18 Arcane missiles** (confirmed 2026-12-21, plan only): max 5; dmg 4+2/lv, cd 1.6·0.92^(lv-1), missiles 2+⌊lv/2⌋ (+volley), fan 1.2 rad, homing, 150 px/s for 1.8 s (about 270 px). Touched by might, haste, volley, penetration and every element (arcane: more reach and homing) | | | |
| Arcane missiles - Blast | No missiles: on every cooldown a pulse rings out from the tower like Frost nova, without the slow. | Each monster inside takes missile hit x count x 50% (4 at lv 1, 24 at lv 5; volley raises the count). Radius 50 + 6/lv px (56-80, x reach), smaller than the nova (80-110). Pulses on cooldown even with nothing in reach. Penetration does nothing. | Area on the monsters at the tower instead of range and homing; half a fan per monster. Target: damage ±15%, measured. Cue: a pink-violet ring with sparkles (the nova is pale blue). |
| Arcane missiles - Beam | A beam that never stops runs from the tower to the farthest monster and hurts everything on its line. | Every monster on the line takes 70% of plain damage per second (count x hit / cooldown, user), in ticks every 0.2 s; haste speeds the ticks. Width 8 px (x reach), to the farthest monster in the arena; target chosen again every 0.5 s (no jitter). Volley adds a beam to the next farthest monster. Element at the thorns rates (like Cleave - Infinite). Penetration does nothing. Ends with the run and on undying. | Steady line damage across the whole arena, but aimed at the least dangerous monster: threats at the tower are hit only when they stand in the line. Target: damage ±15%, measured. Cue: a thin flickering violet line, small sparks where it touches monsters. |

**Cues** (Play tab first, the WoW arena in T11; icons and particles, no text):
- Shards and bounces: small copies of the projectile.
- Stagger: a white flash.
- Volcano: a small dark cone with a glowing top, orange fireballs leaving it in a turning circle.
- Ring: orange bolts circling the tower, a small spark where a new one appears.
- Infinite: a glowing blade circling a horizontal ∞ with a fading trail along it.
- Knockout: two heavy grey blocks sweeping a full circle; a short streak behind each sliding monster.
- Zero: a pale blue disc, frostier toward the tower, crystals drifting inward.
- Iced: a glossy pale ice coat on each iced monster with a white glint, streaks behind sliding monsters.
- Tesla: a crackling blue ring around the tower, sparks between nearby monsters.
- Surge: a pale flash across the arena, a spark on every monster.
- Napalm: an orange patch that fades.
- Meteor: a target marker, then a falling streak.
- Dog: a small dog skidding after a spinning bone, a puff on each knock.
- Bouncy: arcs from monster to monster, then lines pulling the hooked monsters to the last one.
- Blast: a pink-violet ring with sparkles from the tower.
- Beam: a thin flickering violet line to the farthest monster, sparks on the monsters it touches.
- Venom: monsters tinted green while poisoned; a green drop arcing to the next monster on the jump.
- Bramble: the spiky vine ring (the existing dashed ring) and vines on rooted monsters.
- Imps: a small purple mote with a short trail running across the arena, then a purple burst where it hits.
- Void: a dark disk with a purple rim at the core and a ring of particles at the 90 px pull edge streaming inward in a
  spiral the whole 2 s, so the area reads clearly; a collapse burst when it closes. A fill ring on the tower shows the
  count toward the next hole (no text).
- Bulwark: the shield ring refills visibly faster, a short blue pulse when full, and a white flash when it blocks a whole hit.
- Retribution: a thin gold spark back at the attacker per absorbed hit (drawn at most every 0.25 s per monster), and a gold burst ring on break.
- Wrath: a growing glow on the tower.
- Retaliate: red homing bolts.
- Prickly: a small star stuck on the carrier, short sparks to each monster it pricks.
- Highlight: a violet orb over each marked monster, fading in its last second.
- Banish: a white-gold pillar on the target, the monster shrinks into rising motes.
- Scorch: an orange-red ring with rising embers on each scorching monster.
- Glacier: a pale blue ice hexagon that shrinks and drips while it melts, a small burst when it forms.
- Bite: an icy spark jumping from monster to monster, each reached monster tinted pale blue.
- Big: a large silver knife with a short trail; small stars circling each stunned monster.
- Wind: a pale grey turning spiral that tightens, then bursts as a ring of gusts; a streak behind each thrown monster.
- Rapid: short quick arrow streaks with a faint trail.
- Needle: thin red needles; red drops falling from bleeding monsters, more drops the more stacks.

**Tests per path** (`tests/test_survivor_paths.lua`), each on a fixed seed with a hand-built run:
1. The effect happens (for example, a bounce hits a second monster at 60%).
2. The cap holds: no shard from a shard, Tesla hits each monster once per pulse, napalm ≤ 3 patches, the stagger is never added, the
   weaken is never added.
3. Combined with the matching element or upgrade (storm with Surge, bulwark with Layered, venom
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
- [x] T1 (M): Multi-shot: Rapid / Needle (redesigned 2026-12-21, plan only: no code until the user says so; replaces Splinter / Longshot). Verify: arrows path tests (Rapid: cooldown x0.5, damage 50%, same arrows and fan, every level; Needle: 50% hit, one stack per hit with no cap, every hit refreshes the 3 s bleed, all stacks end together 3 s after the last hit, no element on the ticks, ends on death and undying), Play tab streaks and bleed drops.
- [x] T2 (M): Fire bolt: Volcano / Ring (redesigned 2026-12-21, plan only: no code until the user says so; replaces Ricochet / Overcharge). Verify: bolt path tests (Volcano: 75% bolts, a volcano on every 10th fire bolt kill only, at most 2, fireballs 50% with elements, fireball kills do not count, clockwise order, ends on undying; Ring: ring size = count + volley, radius 90 x reach, a hit removes the bolt, one returns per cooldown, never more than the limit), Play tab volcano and ring.
- [x] T3 (M): Cleave: Infinite / Knockout (redesigned 2026-12-21, plan only: no code until the user says so; replaces Whirlwind / Shockwave). Verify: cleave path tests (Infinite: steady thorn-like damage on the ∞ band only, nothing above or below outside it, push at most every 0.5 s, element on the ticks; Knockout: 2 blocks plus volley, each monster hit once per block per circle, cooldown x1.5, the `knockout` slide glides about 1 s and never chains to other monsters), motion tests for the per-preset friction, run-length bound (R5), Play tab ∞ blade and blocks.
- [x] T4 (M): Frost nova: Zero / Iced (redesigned 2026-12-21, plan only: no code until the user says so; replaces Permafrost / Shatter). Verify: nova path tests (Zero: no pulse, slow 0.85 at the edge to 0.4 at the tower, free at once on leaving, 50% damage per second in 0.5 s ticks, SLOW_FLOOR holds with frost aura and chill; Iced: full pulse damage and no slow, every monster in the pulse iced for 2 s, every projectile hit on an iced monster pushes 15 px along its flight, no push once the status ends, ends on undying), motion tests for `gradient`, friction while `iced` and the directional impulse (no direction = away from the tower, unchanged for every existing preset), run-length bound (R5), Play tab cold disc and ice coats.
- [x] T5 (M): Chain lightning: Tesla / Surge (redesigned 2026-12-21, plan only: no code until the user says so; replaces Fork / Overload). Verify: lightning path tests (Tesla: only monsters in the 40 px field start a zap, 1 + volley jumps within 30 px and one sub-jump each, each monster once per pulse, 40% of the hit per second, ends on undying; Surge: cooldown x3, every monster in the arena hit exactly once for 50% with the element, storm arcs never chain, volley does nothing), every level 1..5, Play tab ring and flash.
- [x] T6 (L): Fireball: Napalm / Flamesnake (confirmed; browser built and checked, WoW cue comes with T11). Verify: fireball path tests (napalm patches cap at 3 and end, snake trail cap 40, snake hits each monster once, trail never spawns again), effects.
- [x] T7 (L): Throwing axe: Dog / Bouncy (redesigned 2026-12-21, plan only: no code until the user says so; replaces Whirling / Cleaver). Verify: axe path tests (Dog: the bone never hurts, the dog hits each monster once per throw and knocks it 40 px off the tower, volley adds dogs; Bouncy: at most 10 monsters per axe, each once, 50% and the element, chain ends when nothing is in range, the hit monsters end stacked at the last one hit, never pushing others), motion tests for `drag`, run-length bound (R5), Play tab dog and bounce lines.
- [x] T8 (M): Thorns: Venom / Bramble (design confirmed 2026-12-20; replaces Despair / Ironbark; built with its WoW cue, in-game check open). Remove the venom and bramble upgrades (data, rules, AREAS, icons, bot lists, `test_survivor`, `test_survivor_abilities`, `test_games_ui`, skills page). Verify: thorns path tests (a jumped poison never jumps again, deflect does not poison, root once per monster, every level 1..5), goldens move from the first level-up (intended: two fewer upgrades in the pool), Play tab green drop and vine ring.
- [x] T9 (M): Barrier: Bulwark / Retribution (design confirmed 2026-12-20; replaces Mirror / Layered). Remove the bulwark and retribution upgrades (data, rules incl. the refill on pick, AREAS and DAMAGING lists, icons, bot lists, `test_survivor`, `test_survivor_abilities`, skills page). Verify: barrier path tests (whole-hit block once per refill, reflect 25% of absorbed only, 4.5 s wait after a break, every level 1..5), goldens move from the first level-up (intended), Play tab pulse, flash, sparks and burst.
- [x] T10 (M): Revenge: Wrath / Retaliate. Verify: revenge path tests (cap 3x, bolts aim at the attackers).
- [x] T13 (L): Shadow bolt: Imps / Void (design confirmed 2026-12-20; listed here but built before T11, so T11 covers it too). Verify: shadow path tests (an imp kill never makes an imp, at most 6 imps, Imps bolt never pierces; one hole at a time, only shadow bolt kills count, pull never moves a monster past the centre or into the tower, holes and imps end on undying and at run end), Play tab imps and the void's particle spiral.
- [x] T14 (M): Starfall: Prickly / Highlight (design confirmed 2026-12-21; listed here but built before T11, so T11 covers it too). Verify: starfall path tests (Prickly: no blast, a stuck star never moves or adds up, never pricks its carrier, ends with the carrier and on undying, element on ticks; Highlight: mark refreshed never added, no boost to starfall itself, scales with might), Play tab star sparks and violet orbs.
- [x] T15 (M): Smite: Banish / Scorch (design confirmed 2026-12-21, plan only: no code until the user says so). Verify: smite path tests (Banish: kills the highest-health monster whatever its health, cooldown x3, one strike plus volley, no blast, kill elements trigger; Scorch: 40% strike, 25%/s until death, never adds or spreads, prefers unscorched monsters, element on the ticks), Play tab pillar and scorch rings.
- [x] T16 (M): Ice lance: Glacier / Bite (design confirmed 2026-12-21, plan only: no code until the user says so). Verify: ice lance path tests (Glacier: block in front of the first hit, 50% area hit once on forming and never on touch, at most 4, walkers wait at the edge, 1.5 s melt, ends on undying; Bite: chain through touching monsters, each once, size cap 6 + 2/lv, 20% and the element on every chained monster, storm arcs never chain, SLOW_FLOOR holds, no pierce), motion tests for `wall`, run-length bound (R5), Play tab ice blocks and chain sparks.
- [x] T17 (M): Throwing knives: Big / Wind (design confirmed 2026-12-21, plan only: no code until the user says so). Verify: knife path tests (Big: one knife + volley, damage per second equal to plain, 0.5 s stun on every hit, re-stun allowed, passes through 3; Wind: a whirlwind on every hit, swirl then exactly one throw per monster, no whirlwind damage, at most 3 open, swirling or sliding monsters not caught again, ends on undying), motion tests for `vortex` and `stun`, run-length bound (R5), Play tab big knife, stun stars and whirlwinds.
- [x] T18 (M): Arcane missiles: Blast / Beam (design confirmed 2026-12-21, plan only: no code until the user says so). Verify: arcane path tests (Blast: no missiles, every monster in the ring hit once per pulse for hit x count x 50%, radius 50 + 6/lv x reach, no slow; Beam: always on, targets the farthest monster and re-picks every 0.5 s, every monster on the line takes 70% of plain per second, volley adds beams to the next farthest, ends on undying), every level 1..5, Play tab ring and beam.
- [x] T11 (L): WoW arena cues for all twenty-two paths, deploy, and `verify.md` in-game steps. **STOP: user in game.**
- [x] T12 (S): Docs: README, CHANGELOG, doc.md, and the skills page artifact (with the user's OK, since it is public).

## Review Focus (failure modes a happy-path test would miss)
1. RF1: A path combined with an element or an upgrade, for example Multi-shot - Rapid + an element triggering twice as often, or Surge + storm.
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

- 2026-12-20 (user): T13 Shadow bolt added to this feature (it was not one of the ten). Imps: kills by the shadow
  bolt leave imps that run to the next monster and blow up; the trade-off (Claude's pick, user left it open) is the
  bolt losing pierce, so the imp is where the bolt "ends". Void: every 10th shadow bolt kill opens a black hole for 2 s;
  only shadow bolt kills count (user). The pull is an area of 90 px, not the whole map (user), made visible with
  particles streaming inward over the whole area (user).
- 2026-12-20 (user): T8 Thorns becomes Venom / Bramble: the venom spikes and bramble ring upgrades are removed and turned into
  the two thorns paths, each with a cost (Venom: thorns 40%; Bramble: thorns 60%). Despair / Ironbark are dropped.
  The user left the details to Claude: deflect no longer poisons (the path changes thorns only), and Venom keeps the
  poison jump on death (40 px, once). A full thorns + venom + bramble build was stronger than either path; that nerf is
  intended (paths are sidegrades).
- 2026-12-20 (user): T9 Barrier becomes Bulwark / Retribution: the two barrier upgrades are removed and turned into
  its paths; Mirror / Layered are replaced, but each path borrows one piece of them (user). Claude's pick of the pieces:
  Bulwark blocks the breaking hit whole (Layered), Retribution reflects 25% of absorbed damage (Mirror), with its blast
  lowered to 1x the shield to pay for it. Retribution's cost is the 4.5 s wait after a break (user). Bulwark: shield
  10/lv, refill after 1.5 s at 40/s.
- 2026-12-21 (build): the Void kill count is capped at one hole's worth (10): kills while a hole is open do not bank a second hole.
- 2026-12-21 (user): T14 Starfall added to this feature (not one of the ten). Prickly: stars hit only their target at
  80% (the clearer trade, user) and stick for 3 s, pricking monsters that touch the carrier at 40% of the hit per
  second; the pricks carry Starfall's element at the thorns rates (user). Highlight: starfall hits 50%, marked monsters
  take +8% per starfall level more from every other source for 4 s, and the mark scales with might (user).
- 2026-12-21 (user): T15 Smite added (not one of the ten), plan only for now. Banish kills its target outright, also
  bosses once they are added (no cap), with cooldown x3 and one strike plus volley at the highest-health monsters.
  Scorch: 40% strike, 25% of the hit per second until death, strikes prefer unscorched monsters; the ticks carry
  Smite's element at the thorns rates (user, same as Prickly).
- 2026-12-21 (user): T3 Cleave redesigned, plan only: Infinite (a blade on a fixed horizontal 8, constant thorn-like damage
  on its band, low push; the 8 never turns, user) and Knockout (two blocks a full circle, volley adds blocks, hockey-puck
  knockback with low friction, no collisions between monsters, user) replace Whirlwind / Shockwave.
- 2026-12-21 (user): T16 Ice lance added (not one of the ten), plan only. Glacier: melting ice blocks that cannot be
  passed; forming one hits the monsters inside it (an area hit), touching it later does not (user). Bite (user's name,
  was "Frosties"): the slow chains through touching monsters, each once; chained monsters take low damage and the
  lance's element, storm included (user: "lightning should be applied by it").
- 2026-12-21 (user): T17 Throwing knives added (not one of the ten), plan only. Big: one big knife (+volley) that stuns,
  stunlock is fine (no immunity). Wind: on every hit a whirlwind swirls monsters in a circle toward its centre and
  flings them out around once, one big push and nothing more.
- 2026-12-21 (user): T1 Multi-shot redesigned, plan only: Rapid (twice the fire rate at reduced damage, all arrows kept)
  and Needle (a bleed stack per hit, no cap, every hit refreshes the whole bleed) replace Splinter / Longshot.
- 2026-12-21 (user): T2 Fire bolt redesigned, plan only: Volcano (every 10th fire bolt kill raises a volcano spitting a
  clockwise ring of small fireballs with the elements) and Ring (bolts circle the tower at 90 px, gone on a hit, back
  after the cooldown, capped at count + volley) replace Ricochet / Overcharge.
- 2026-12-21 (user): T7 Throwing axe redesigned, plan only: Dog (a harmless bone, a dog slides after it and knocks
  every monster it touches 40 px away for 100%, once per throw) and Bouncy (hops through up to 10 monsters for 50%
  each, then drags them all to the last one hit so they stack) replace Whirling / Cleaver.
- 2026-12-21 (user): T18 Arcane missiles added (not one of the ten), plan only. Blast (the user's "arcane", renamed:
  my naming, user): a pulse around the tower like Frost nova, no slow, half a fan per monster. Beam (the user's
  "arcane tower", renamed): a beam that never stops to the farthest monster, 70% of plain per second on every
  monster in the line (user).
- 2026-12-21 (user): T4 Frost nova redesigned, plan only: Zero (the user's "0": a constant cold field, slow
  stronger toward the tower, half damage) and Iced (the pulse freezes the ground, later changed to an `iced` status per monster; on ice every projectile hit shoves
  the monster along the projectile's flight, user, through a new general directional impulse in motion.ts) replace
  Permafrost / Shatter.
- 2026-12-21 (user): T5 Chain lightning redesigned, plan only: Tesla (a thorns-like field that zaps on pulses;
  each zap jumps to 1 + volley monsters within 30 px, with sub-jumps) and Surge (cooldown x3, every monster in the
  arena hit once for 50% with full element effects, volley does nothing) replace Fork / Overload.
- 2026-12-21 (user): The remaining paths (T1-T5, T7, T14-T18) are built on the shared blocks of feature 193, which is
  built first. Frost nova - Iced uses a per-monster `iced` status instead of iced ground (user).

- 2026-12-21 (tests): the Highlight sidegrade test now measures a wider build (bolt, knives, arrows, lightning at 3): with
  two attacks only, starfall's halved hit outweighed the +8%/level mark. Numbers unchanged (HIT 0.5, MARK 0.08).
- 2026-12-23 (user): every split path deals 10% more damage, so a path is now a little stronger than plain, not an exact
  sidegrade: one factor, `PATH_DAMAGE` = 1.1, on the ability's hit; the parity targets above move up by it. Displacement
  (knockbacks, pulls, drags, throws) is stronger; the size, about 30%, is Claude's pick.
- 2026-12-23 (user): Fire bolt - Ring starts with all its bolts and refills twice as fast (`RING_COOLDOWN` = 0.5; the lap
  speed stays: Claude's reading of "attack speed").

## Open questions
- None open: every design in the table is confirmed.
