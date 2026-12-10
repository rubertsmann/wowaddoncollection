# Companion duels: 100 abilities catalog

Status: done | Since version: 1.6.0 (planned) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Companion duels get 100 learnable abilities over 8 elements (physical, fire, frost, nature, arcane, shadow, holy, storm)
and 4 rarities (40 common, 30 rare, 20 epic, 10 legendary). A companion fights with exactly 4 moves: the base moves
until it learns abilities (learning with spellbooks is 097). Abilities bring cooldowns, misses, element strengths and
weaknesses by creature type, damage and healing over time, stuns, sleep, shields, counters, arena fields and more.

## How to use
- Battle view: the Fight menu shows the companion's 4 moves: icon, element icon, name in the rarity colour, a clock
  badge with the turns a move still waits, a red badge with the reason when it can't be used now. The tooltip names
  element, rarity, power, accuracy and cooldown. Statuses are icons on the plate (tooltip: what it does, turns left);
  an arena field is an element badge between the plates.
- Dev build only (no spellbooks yet): `/ggd duel moves` lists my companions with their 4 moves;
  `/ggd duel learn <n> <slot> <ability id>` or `/ggd duel learn <n> random` sets them; `/ggd duel icons` checks every
  ability, element and status icon in the client; the bot seat (`/ggd duel bot`) gets random abilities.

## How it works
- Modules: `Core/Minigames/DuelAbilities.lua` (the catalog as data, learners, matchups, the move list rules, one helper
  per effect type and the generic resolve), `Core/Minigames/DuelMoves.lua` (status list helpers, damage with matchup,
  field, guard, block, shield, pierce, counter), `Core/Minigames/Duel.lua` (turn start: field, shield, damage and heal
  over time, stun/sleep skip, charged move; turn end: cooldowns, silence, taunt; checksum covers all of it),
  `Core/Minigames/DuelBot.lua` (skips moves that change nothing; `Simulate` for balance runs),
  `Core/View/DuelModel.lua` + `UI/DuelView.lua` (lines, plans, status icons, field badge, card stats).
- Data (SavedVariables): `roster[uid].mv` = the 4 move ids, optional (absent = base moves); repaired on load (a move
  the type may not know, an unknown id or a repeat becomes a base move). No schema bump.
- Messages: the duel `team` message carries each fighter's `mv`: exactly 4 distinct ids its type `ty` may know, else
  the team is bad and the duel ends as desync. Numbers come from the catalog, never from the wire.
- Rules: see spec.md Decisions (turn start/end, switch reset, accuracy, chance per hit, damage order).
- Balance: `GG_TEST=balance DUEL_BALANCE=full luajit tests/run.lua` prints mirror win shares per rarity.

## Localization
100 names, 100 descriptions, element and rarity names, journal lines, status titles and refusal texts in deDE.
Only ids go on the wire.

## Limits and known issues
- Mirror balance: under the bot, abilities that deal damage win 60-84% of mirrors against utility ones of the same
  rarity (44 of 100 above 60%); Taunt (5%), Soul Sacrifice (3%) and Eclipse (8%) rarely win. Open for a tuning pass.
- A stunned or sleeping companion skips its turn on its own: no switch out while asleep.
- Icons are picked from classic icon names; `/ggd duel icons` lists any this client lacks (they show the question mark).

## Abilities (written by `luajit tools/duel_abilities_doc.lua`)
| id | name | element | rarity | power | acc. | cd | effects | learners |
|---|---|---|---|---|---|---|---|---|
| rake | Rake | physical | common | 50 | 90 | 0 | - | all |
| headbutt | Headbutt | physical | common | 40 | 100 | 1 | stun(chance=15) | all |
| doubleSwipe | Double Swipe | physical | common | 24 | 100 | 1 | multiHit(maximum=2, minimum=2) | all |
| toughenHide | Toughen Hide | physical | common | 0 | 100 | 2 | stage(stages=1, stat=def, who=self); heal(pct=10) | all |
| hamstring | Hamstring | physical | common | 30 | 100 | 1 | stage(stages=-1, stat=atk, who=target) | all |
| rendingBite | Rending Bite | physical | rare | 40 | 100 | 2 | dot(kind=bleed, pct=6, turns=3) | all |
| counterStance | Counter Stance | physical | rare | 0 | 100 | 3 | counter(pct=50) | all |
| bodySlam | Body Slam | physical | rare | 70 | 100 | 2 | recoil(pct=20) | all |
| sunderArmor | Sunder Armor | physical | rare | 35 | 100 | 2 | stage(stages=-1, stat=def, who=target) | all |
| frenzy | Frenzy | physical | epic | 25 | 100 | 3 | multiHit(maximum=5, minimum=2) | beast, demon, critter |
| finishingBlow | Finishing Blow | physical | epic | 50 | 100 | 3 | execute(below=30, bonus=100) | all |
| ironWall | Iron Wall | physical | epic | 0 | 100 | 4 | stage(stages=2, stat=def, who=self); guard(share=25) | giant, mechanical |
| earthshatter | Earthshatter | physical | legendary | 120 | 90 | 4 | charge; pierce | elemental, giant |
| lastStand | Last Stand | physical | legendary | 0 | 100 | 5 | requires(condition=selfBelow, value=30); heal(pct=50); stage(stages=1, stat=atk, who=self) | beast, humanoid, critter |
| emberSpit | Ember Spit | fire | common | 40 | 100 | 0 | dot(chance=10, kind=burn, pct=5, turns=3) | all |
| searingClaw | Searing Claw | fire | common | 50 | 100 | 1 | - | all |
| kindle | Kindle | fire | common | 0 | 100 | 2 | stage(stages=1, stat=atk, who=self); hot(pct=5, turns=2) | all |
| smokeScreen | Smoke Screen | fire | common | 0 | 100 | 2 | stage(stages=-1, stat=atk, who=target); guard(share=75) | all |
| cinderToss | Cinder Toss | fire | common | 35 | 100 | 0 | bonusVsStatus(bonus=50, status=burn) | all |
| immolate | Immolate | fire | rare | 30 | 100 | 2 | dot(kind=burn, pct=7, turns=3) | all |
| flameShield | Flame Shield | fire | rare | 0 | 100 | 3 | shield(pct=20, turns=2); counter(pct=25) | all |
| scorch | Scorch | fire | rare | 65 | 95 | 2 | - | all |
| heatWave | Heat Wave | fire | rare | 45 | 100 | 3 | field(bonus=25, element=fire, turns=3) | all |
| inferno | Inferno | fire | epic | 85 | 90 | 3 | dot(chance=50, kind=burn, pct=6, turns=3) | all |
| phoenixEmber | Phoenix Ember | fire | epic | 0 | 100 | 5 | cleanse; hot(pct=10, turns=4) | dragonkin, elemental |
| blazingSun | Blazing Sun | fire | epic | 0 | 100 | 5 | field(bonus=50, element=fire, turns=5) | all |
| dragonfire | Dragonfire | fire | legendary | 140 | 95 | 4 | dot(kind=burn, pct=8, turns=2); recoil(pct=25) | dragonkin |
| frostbite | Frostbite | frost | common | 40 | 100 | 0 | stun(chance=10) | all |
| iceShard | Ice Shard | frost | common | 50 | 100 | 1 | - | all |
| chillingMist | Chilling Mist | frost | common | 0 | 100 | 2 | stage(stages=-1, stat=atk, who=target) | all |
| frostArmor | Frost Armor | frost | common | 0 | 100 | 2 | stage(stages=1, stat=def, who=self); shield(pct=10, turns=1) | all |
| snowball | Snowball | frost | common | 20 | 100 | 0 | multiHit(maximum=3, minimum=1) | all |
| glacialGrip | Glacial Grip | frost | rare | 35 | 100 | 3 | stun(chance=50) | all |
| iceLance | Ice Lance | frost | rare | 40 | 100 | 1 | bonusVsStatus(bonus=100, status=control) | all |
| shatter | Shatter | frost | rare | 55 | 100 | 3 | dispel | all |
| hailstorm | Hailstorm | frost | rare | 30 | 100 | 3 | field(bonus=25, element=frost, turns=4) | all |
| deepFreeze | Deep Freeze | frost | epic | 0 | 90 | 4 | sleep(turns=2) | all |
| blizzard | Blizzard | frost | epic | 75 | 90 | 3 | stage(chance=50, stages=-1, stat=atk, who=target) | all |
| absoluteZero | Absolute Zero | frost | legendary | 110 | 95 | 4 | stun(chance=100); selfStun | elemental, undead |
| thornLash | Thorn Lash | nature | common | 40 | 100 | 0 | dot(chance=20, kind=bleed, pct=5, turns=2) | all |
| venomFang | Venom Fang | nature | common | 30 | 100 | 1 | dot(kind=poison, pct=4, turns=4) | all |
| oakhide | Oakhide | nature | common | 0 | 100 | 2 | stage(stages=1, stat=def, who=self); hot(pct=5, turns=2) | all |
| sporeCloud | Spore Cloud | nature | common | 0 | 100 | 3 | sleep(chance=40, turns=2) | all |
| entangle | Entangle | nature | common | 25 | 100 | 2 | stun(chance=30) | all |
| rejuvenate | Rejuvenate | nature | rare | 0 | 100 | 3 | hot(pct=8, turns=4) | all |
| sappingRoots | Sapping Roots | nature | rare | 40 | 100 | 2 | lifesteal(pct=50) | all |
| toxicCloud | Toxic Cloud | nature | rare | 0 | 100 | 3 | dot(kind=poison, pct=5, turns=5); stage(stages=-1, stat=def, who=target) | all |
| stampede | Stampede | nature | rare | 65 | 95 | 2 | - | beast, giant |
| overgrowth | Overgrowth | nature | epic | 0 | 100 | 5 | field(bonus=50, element=nature, turns=5); hot(pct=5, turns=3) | all |
| wildGrowth | Wild Growth | nature | epic | 0 | 100 | 4 | teamHeal(pct=20) | all |
| plagueBite | Plague Bite | nature | epic | 50 | 100 | 3 | dot(kind=poison, pct=6, turns=4); stage(stages=-1, stat=def, who=target) | undead, aberration |
| wrathOfTheWilds | Wrath of the Wilds | nature | legendary | 100 | 95 | 4 | dot(kind=poison, pct=6, turns=3); lifesteal(pct=30) | beast |
| arcaneBolt | Arcane Bolt | arcane | common | 35 | 100 | 0 | pierce | all |
| manaSpark | Mana Spark | arcane | common | 50 | 100 | 1 | - | all |
| mirrorImage | Mirror Image | arcane | common | 0 | 100 | 2 | guard(share=50) | all |
| manaShield | Mana Shield | arcane | common | 0 | 100 | 2 | shield(pct=15, turns=3) | all |
| blink | Blink | arcane | common | 0 | 100 | 2 | guard(share=0); noRepeat | all |
| counterspell | Counterspell | arcane | rare | 20 | 100 | 3 | silence(turns=2) | all |
| arcaneMissiles | Arcane Missiles | arcane | rare | 18 | 100 | 2 | multiHit(maximum=5, minimum=3) | all |
| polymorph | Polymorph | arcane | rare | 0 | 85 | 4 | sleep(turns=1) | dragonkin, humanoid |
| nullify | Nullify | arcane | rare | 30 | 100 | 2 | dispel | all |
| timeWarp | Time Warp | arcane | epic | 0 | 100 | 5 | resetCooldowns; stage(stages=1, stat=atk, who=self) | dragonkin, mechanical, aberration |
| arcaneBarrage | Arcane Barrage | arcane | epic | 80 | 100 | 3 | pierce | all |
| riftCollapse | Rift Collapse | arcane | legendary | 130 | 85 | 4 | dispel | demon, aberration |
| gloomStrike | Gloom Strike | shadow | common | 45 | 100 | 0 | - | all |
| hex | Hex | shadow | common | 0 | 90 | 2 | stage(stages=-1, stat=atk, who=target); stage(stages=-1, stat=def, who=target) | all |
| lifeTap | Life Tap | shadow | common | 35 | 100 | 1 | lifesteal(pct=50) | all |
| dread | Dread | shadow | common | 0 | 100 | 3 | stun(chance=50) | all |
| siphon | Siphon | shadow | common | 30 | 100 | 1 | dot(kind=decay, pct=4, turns=3) | all |
| nightmare | Nightmare | shadow | rare | 75 | 100 | 2 | requires(condition=targetAsleep) | all |
| shadowStep | Shadow Step | shadow | rare | 45 | 100 | 2 | pierce | all |
| vampiricBite | Vampiric Bite | shadow | rare | 50 | 100 | 2 | lifesteal(pct=40) | beast, undead |
| taunt | Taunt | shadow | rare | 0 | 100 | 3 | taunt(turns=2) | all |
| soulRend | Soul Rend | shadow | epic | 65 | 100 | 3 | dot(kind=decay, pct=6, turns=3) | all |
| darkPact | Dark Pact | shadow | epic | 0 | 100 | 4 | selfDamage(pct=20); stage(stages=2, stat=atk, who=self) | demon |
| eclipse | Eclipse | shadow | epic | 0 | 100 | 5 | field(bonus=50, element=shadow, turns=5) | all |
| deathMark | Death Mark | shadow | legendary | 60 | 100 | 5 | execute(below=25, kill=true) | demon, undead |
| soulSacrifice | Soul Sacrifice | shadow | legendary | 150 | 100 | 0 | sacrifice | demon, undead |
| smite | Smite | holy | common | 45 | 100 | 0 | - | all |
| mendingLight | Mending Light | holy | common | 0 | 100 | 2 | heal(pct=25) | all |
| blessing | Blessing | holy | common | 0 | 100 | 2 | cleanse; stage(stages=1, stat=def, who=self) | all |
| radiantSpark | Radiant Spark | holy | common | 35 | 100 | 1 | heal(pct=10) | all |
| judgment | Judgment | holy | common | 40 | 100 | 1 | bonusVsStatus(bonus=50, status=boosted) | all |
| divineAegis | Divine Aegis | holy | rare | 0 | 100 | 4 | shield(pct=35, turns=2) | all |
| holyNova | Holy Nova | holy | rare | 40 | 100 | 3 | teamHeal(pct=10) | all |
| consecrate | Consecrate | holy | rare | 30 | 100 | 3 | field(bonus=25, element=holy, turns=4) | all |
| layOnHands | Lay on Hands | holy | epic | 0 | 100 | 5 | heal(pct=60) | humanoid |
| righteousFury | Righteous Fury | holy | epic | 80 | 100 | 3 | stage(stages=1, stat=atk, who=self) | all |
| dawnbreaker | Dawnbreaker | holy | legendary | 110 | 100 | 4 | teamHeal(pct=15); cleanse | dragonkin, humanoid |
| staticSpark | Static Spark | storm | common | 40 | 100 | 0 | stun(chance=10) | all |
| gust | Gust | storm | common | 30 | 100 | 3 | forceSwitch | all |
| shockJolt | Shock Jolt | storm | common | 50 | 100 | 1 | - | all |
| tailwind | Tailwind | storm | common | 0 | 100 | 2 | stage(stages=1, stat=atk, who=self); guard(share=75) | all |
| staticCharge | Static Charge | storm | common | 0 | 100 | 2 | counter(pct=30) | all |
| chainLightning | Chain Lightning | storm | rare | 22 | 100 | 2 | multiHit(maximum=3, minimum=3) | all |
| thunderclap | Thunderclap | storm | rare | 55 | 100 | 2 | stage(chance=50, stages=-1, stat=atk, who=target) | all |
| cyclone | Cyclone | storm | rare | 0 | 75 | 4 | stun(chance=100) | all |
| thunderstorm | Thunderstorm | storm | epic | 0 | 100 | 5 | field(bonus=50, element=storm, turns=5) | all |
| ballLightning | Ball Lightning | storm | epic | 90 | 85 | 3 | stun(chance=20) | elemental, mechanical |
| wrathOfTheStorm | Wrath of the Storm | storm | legendary | 45 | 100 | 4 | multiHit(maximum=3, minimum=3); stun(chance=30) | elemental, mechanical |

## Changelog line
- Duel abilities: 100 abilities over 8 elements and 4 rarities, with cooldowns, misses, type matchups, statuses and
  arena fields; a companion fights with 4 moves.
