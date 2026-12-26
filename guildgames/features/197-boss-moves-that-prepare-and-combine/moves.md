# The 152 moves by category

**Scope changed:** only the 15 moves listed in spec.md are still built. The other rows stay as a pool of ideas, for example for
the raids.

First values: `P` = power (the base Attack has 28, a plain legendary hit about 100), `%` of health = of maximum health,
turns = the holder's own turns. Accuracy 100 and cooldown 4 unless noted. The building blocks are in spec.md.
Checked by script on 2026-12-26 against `Core/Data/BossMoveData.lua`: all 152 bosses, each once, no name twice and none
already used by another move.

## A. Marks: something sits on the enemy until it, or your next hit, sets it off
Counterplay: switch out, cleanse, or don't do the thing the mark waits for.

| npc | boss | move | element | what it does |
|---|---|---|---|---|
| 11518 | Jergosh | Curse of Weakness | shadow | P30. The target's next 2 attacks deal 40% less, and each one raises your attack by one stage. |
| 3671 | Anacondra | Druid's Slumber | nature | P40. The target gets drowsy: after its next turn it sleeps for 2 turns, unless it switches out first. |
| 3674 | Skum | Living Conductor | storm | P40. Charges the target for 3 turns: your next hit deals 50% more and arcs to a waiting enemy for half. |
| 3673 | Serpentis | Serpent's Lullaby | nature | 75% chance of sleep for 2 turns; the hit that wakes the target deals 80% more. |
| 643 | Sneed | Disarm | physical | P50. The move the target used last is locked for 3 turns. |
| 1763 | Gilnid | Molten Metal | fire | P40. For 3 turns the target burns itself for 8% every time it attacks. |
| 647 | Greenskin | Poisoned Harpoon | nature | P45, poison 4% for 3 turns. If the target switches out while harpooned, the hook tears out 20% of its health. |
| 3914 | Rethilgore | Soul Tether | shadow | P35. For 3 turns, 40% of all damage the target takes heals you, whatever caused it. |
| 3887 | Silverlaine | Veil of Shadow | shadow | P55. The target's next heal within 4 turns heals you instead. |
| 4274 | Fenrus | Toxic Saliva | nature | P30, poison 5% for 4 turns; while it lasts your hits heal you for 25% of their damage. |
| 4831 | Sarevess | Frost Nova | frost | P40. The target can't switch for 2 turns; your next hit shatters the ice for 60% more damage. |
| 6243 | Gelihast | Murloc Net | physical | P40. The next move with a cooldown the target uses within 3 turns fails, and the cooldown still starts. |
| 1696 | Targorr | Dead Man Walking | physical | P30. Sentenced for 4 turns: once the target is below 35% health, the axe falls for P110. |
| 1663 | Dextren Ward | Intimidating Shout | physical | P40, attack down one stage. The next time you hit the target, it panics and a random team member takes its place. |
| 6229 | Pummeler | Crowd Pummel | physical | 2 hits of P28. The target's readiest cooldown move is locked for 3 turns. |
| 4428 | Jargba | Dominate Mind | shadow | The target's next attack within 2 turns hits itself for 60% of its damage. |
| 3983 | Vishas | Confession | fire | P40. For 3 turns, every turn the target does not attack burns it for P55. |
| 7355 | Tuten'kash | Web Spray | nature | P50. For 3 turns, every cooldown the target starts lasts 2 turns longer. |
| 7291 | Galgann | Amplify Flames | fire | P35, burn 5% for 3 turns. The target takes 40% more fire damage, and every fire hit adds a turn to the burn. |
| 7796 | Nekrum | Fevered Plague | nature | P35. Poison that grows: 4%, 6%, 8%, 10%. If the target switches out, its replacement catches it. |
| 12258 | Razorlash | Puncture | physical | P40, bleed 4% for 4 turns; each of your hits deepens the wound by 2%. |
| 5721 | Dreamscythe | Dreaming Wind | nature | P50. Blows the target out of the ring; its replacement comes in drowsy and sleeps after its first turn. |
| 5710 | Jammal'an | Prophet's Hex | shadow | P45. The target's raised stats turn into lowered ones; so does its next raise within 3 turns. |
| 8443 | Hakkar | Corrupted Blood | shadow | P30, decay 5% for 3 turns on the whole enemy team; waiting ones suffer it when they enter. |
| 9056 | Darkvire | Architect's Flaw | physical | P35. Finds the weak spot: your next hit ignores defense, block and shield and deals 50% more. |
| 9543 | Screwspigot | Gouge | physical | P20. The target skips its next turn, and your next hit deals 40% more. |
| 9236 | Vosh'gajin | Curse of Blood | shadow | P25. The next 3 hits on the target deal 35% more, no matter which of your companions lands them. |
| 9736 | Zigris | Stun Bomb | fire | Sticks to the target and explodes after its next turn: P95 and 60% stun. If it switches out, the newcomer gets the bomb. |
| 11490 | Zevrim | Altar of Sacrifice | shadow | P25. For 3 turns the target loses 8% a turn and you gain it; ends when the target hits you. |
| 14327 | Lethtendris | Curse of Thorns | shadow | P40. For 3 turns, 35% of the damage the target deals strikes it as well. |
| 11496 | Immol'thar | Eyes of Immol'thar | shadow | P30. One eye opens on the target each of your turns, up to 3; each weakens its attacks by 10%, the third stuns it. |
| 10505 | Malicia | Call of Graves | shadow | P25. In 3 turns the grave calls for P130, unless the target has switched out by then. |
| 10901 | Polkelt | Volatile Infection | nature | P30, poison 4% for 3 turns; when it ends it bursts for P70 and hits a waiting enemy for half. |
| 10502 | Illucia Barov | Echoing Silence | shadow | P40, silence for 2 turns; every move the silenced target makes echoes back for P30. |
| 10516 | The Unforgiven | Unrelenting Anguish | shadow | P30, decay 3% for 5 turns; every attack the target makes deepens it by 2%. |
| 10436 | Anastari | Possess | shadow | The target's next attack within 2 turns hits a waiting member of its own team; alone, it hits itself for half. |
| 10437 | Nerub'enkan | Scarab Swarm | nature | P35. For 3 turns the swarm eats one raised stat or the shield each turn, and bites for 5%. |

## B. Traps and stances: something waits on you until the enemy makes the wrong move
Counterplay: wait it out, use a move that doesn't trigger it, dispel.

| npc | boss | move | element | what it does |
|---|---|---|---|---|
| 3653 | Kresh | Snapping Shell | physical | The next hit on you deals 75% less, and you snap back for P75 and lower the attacker's defense by one stage. |
| 4887 | Ghamoo-ra | Spiked Shell | physical | Defense up one stage; for 3 turns every hit on you costs the attacker 8% of its health. |
| 12902 | Lorgus Jett | Lightning Shield | storm | Three charges for 5 turns; every hit on you discharges one for P35. |
| 1716 | Bazil Thredd | Smoke Bomb | physical | The next hit on you misses; if one did, your next attack out of the smoke deals 80% more. |
| 1720 | Ironknuckle | Iron Knuckles | physical | The next hit on you is halved; what you held back is added twice to your next attack. |
| 4542 | Fairbanks | Power Word: Shield | holy | Shield of 25% for 3 turns. Broken, it bursts for P70; if it holds, what is left heals you. |
| 7023 | Sentinel | Reflective Plating | storm | P40. For 3 turns the first stun, sleep, damage over time or lowered stat meant for you strikes its sender. |
| 4854 | Grimlok | Crystalline Gaze | nature | P30. Whoever hits you before your next turn turns to crystal and skips its next turn. |
| 7272 | Theka | Scarab Shell | nature | For 2 turns physical hits deal 70% less, and every attacker catches poison of 6% for 3 turns. |
| 13282 | Noxxion | Divide | nature | For 2 turns hits on you deal 40% less, and each one splits off a spawn that strikes for P40 on your next turn. |
| 5722 | Hazzas | Lucid Dream | nature | P40. If you would faint within 2 turns, you stay up with 1 health and wake with your attack raised by one stage. Once per duel. |
| 9018 | Gerstahn | Shadow Shield | shadow | Shield of 25% for 3 turns; everyone who hits it decays for 5% over 3 turns. |
| 9024 | Loregrain | Fire Ward | fire | P30. The next hit on you that is not physical is swallowed, and your next attack deals 60% more. |
| 9016 | Bael'Gar | Magma Skin | fire | P35. For 3 turns everyone who hits you burns for 6% over 3 turns. |
| 9502 | Phalanx | Hold the Line | fire | The next hit on you is halved; if one came, your next turn opens with a P80 thrust before your own move. |
| 10584 | Urok | Roar of Doom | shadow | P30. The next attacker is terrified: its hit lands at half strength and a random team member takes its place. |
| 11486 | Tortheldrin | Stolen Magic | arcane | P35. For 2 turns, any heal, shield or raised stat the enemy gives itself goes to you. |
| 14322 | Kreeg | Spilled Drink | physical | The first hit on you within 3 turns spills your drink: attack up two stages and 15% healed. |
| 14323 | Slip'kik | Slip'kik's Ice Trap | frost | P30. Stays until it snaps: the next enemy to enter the ring is hit for P50 and frozen for a turn. |
| 14325 | Kromcrush | Retaliation | physical | Only below 60% health: for 3 turns 60% of every hit goes back to the attacker. |
| 10503 | Jandice Barov | Barov's Illusions | arcane | Three illusions for 4 turns: each hit may strike an illusion instead of you, and every one that breaks deals P25. |
| 10508 | Frostwhisper | Phylactery | frost | P40. If you faint within 3 turns, you rise again with 25% health at your side's next turn. Once per duel. |

## C. Build-up: you spend turns or take risks now for one big moment
Counterplay: stun, sleep or force out the one who builds; finish it before the release.

| npc | boss | move | element | what it does |
|---|---|---|---|---|
| 11519 | Bazzalan | Envenomed Blade | nature | Your next 2 damaging moves also poison for 7% over 3 turns, and deal 40% more to a poisoned target. |
| 3669 | Cobrahn | Shed Skin | nature | Removes everything harmful from you and heals 15%; your next attack deals 40% more, and 30% more again per thing removed. |
| 3670 | Pythas | Gathering Thunder | storm | P50, cooldown 2. Every use in this duel leaves a cloud: 25 more power each, up to 3. |
| 644 | Rhahk'Zor | Foreman's Swing | physical | Winds up: your next damaging move deals 120% more and can't be blocked. |
| 646 | Smite | Smite's Arsenal | physical | A new weapon each use: swords (3 hits of P30), axe (P80, bleed 6% for 3 turns), hammer (P95, stun), then from the start. |
| 4279 | Odo | Howling Rage | physical | P35. For 3 turns every hit you take raises your attack by one stage. |
| 12876 | Aquanis | Rising Tide | frost | P30. The tide rises on each of your turns: 15% more damage each time, up to 60%, until you leave the ring. |
| 1717 | Hamhock | Bloodlust | physical | Your next damaging move strikes a second time at 80% strength. |
| 6235 | Electrocutioner | Overload | storm | First use charges the coils, every turn you wait adds 40 power, up to 3; the second use releases P60 plus all of it. |
| 4422 | Agathelos | Rampage | physical | P40, no cooldown. Each use in a row adds 20 power, up to 100, and costs you a stage of defense. |
| 6487 | Arcanist Doan | Detonation | arcane | A bubble of 25% for 1 turn, then everything explodes: P120 if the bubble held, P60 if it broke. |
| 7357 | Mordresh | Kindled Bones | fire | P35. For 5 turns every damaging move of yours lights an ember; the third explodes for P90. |
| 7228 | Ironaya | Stone Awakening | physical | First use: defense up one stage and the keystone turns. Second use within 5 turns: P135 and 60% stun. |
| 7267 | Sandscalp | Sandfury Bloodthirst | physical | P60. For 5 turns, every enemy you finish raises your attack by one stage and readies all your moves. |
| 12203 | Landslide | Landslide | physical | P20 now, P40 on your next turn and P80 on the one after, next to your own moves; stops when you are stunned. |
| 13601 | Gizlock | Goblin Dragon Gun | fire | Spits P40 of fire on this and your next 2 turns next to your own moves; each time a 20% chance it backfires on you. |
| 8580 | Atal'alarion | Six Serpents | physical | P160, only after you have used your three other moves since entering; then the statues go dark again. |
| 9025 | Roccor | Ground Tremor | physical | P45, then an aftershock of P25 on your next 2 turns; each has a 25% chance to stun. |
| 9017 | Incendius | Falling Pillar | fire | In 2 turns a pillar of fire falls for P150 on whoever stands there then. Can't be blocked. |
| 8983 | Argelmach | Golem Assembly | storm | P40. Every damaging move you use adds a part for the rest of the duel; the third finishes a golem that strikes for P100 and takes the next hit. |
| 9537 | Hurley | Drunken Rage | physical | For 3 turns your attack rises by one stage a turn; then the hangover: you skip a turn. |
| 9156 | Flamelash | Burning Spirits | fire | P30. A spirit joins you each turn, up to 4, 15% more damage each; every hit you take puts one out. |
| 9816 | Emberseer | Break the Shackles | fire | P20. Strength grows for 3 turns; then you are free: everything harmful ends, P120 hits the enemy, attack up one stage. |
| 10429 | Rend Blackhand | Dragonback | fire | P40 and you take off: nothing can hit you until your next turn, when you land for P75. |
| 11492 | Alzzin | Wildshaping | nature | A new shape each use: treant (30% healed), dire wolf (2 hits of P50), satyr (P80, attack and defense of the target down one stage). |
| 11487 | Kalendris | Shadowform | shadow | P30. For 4 turns you deal 35% more and take 20% less, but can't be healed. |
| 14324 | Cho'Rush | Change of Garb | arcane | A new robe each use: priest (P40, 25% healed, cleansed), mage (P110), shaman (P70, storm damage up 40% for 3 turns). |
| 10506 | Kirtonos | Blood of Innocents | shadow | Costs 15% of your health: your next 2 damaging moves deal 60% more and heal you for 40% of it. |
| 11622 | Rattlegore | Pile of Bones | physical | P60, 30% stun. Every companion that has fainted in this duel, on either side, adds 25 power, up to 100. |
| 10432 | Vectus | Unstable Experiment | fire | Goes off in 1 to 3 turns, nobody knows when: P130 on whoever faces you, 20% of it on you. |
| 10558 | Forresten | Enchanting Lullaby | arcane | Three verses on three turns next to your own moves: attack down, defense down, then sleep for 2 turns. Ends when you are stunned. |
| 10808 | Timmy | Pent-up Cruelty | physical | P50, plus 2 power for every 1% of health you lost since your last use, up to 100 more. |
| 10438 | Maleki | Pale Drain | shadow | A beam for 3 turns: P35, P50, P70, half of it heals you. It ends early when you use another move. |

## D. Combos: it reads what came before, and pays for the right order
Built. The final numbers are in `Core/Minigames/DuelBossMoves.lua`; the ones below are the starting values.
Counterplay: cleanse the status, break the order with a stun or a forced switch. Every condition can be met with common
or rare books that everyone may learn.

| npc | boss | move | element | what it does |
|---|---|---|---|---|
| 11517 | Oggleflint | Follow-through | physical | P65. Right after a damaging move it swings on: a second hit of P45, and a waiting enemy takes half. |
| 3886 | Razorclaw | Butcher's Cut | physical | P60. On a bleeding target the wound tears open: all the bleeding left, doubled, at once. |
| 4278 | Springvale | Hammer of Justice | holy | P70. Right after a move without damage it always stuns. |
| 4830 | Old Serra'kis | Feeding Frenzy | physical | P60. A bleeding target, or one below 50% health, is bitten twice, and you heal 30% of the damage. |
| 4832 | Kelris | Dream Eater | shadow | P30 and 50% sleep for 2 turns; on a sleeping target P120 instead, and it sleeps on. |
| 4543 | Thalnos | Bloodfire | fire | P45. Sets off every damage over time on the target: all that is left, one and a half times, at once. |
| 3976 | Mograine | Avenge the Fallen | holy | P65, plus 35 for every fainted member of your team, up to 105 more. |
| 8567 | Glutton | Feast on Disease | nature | P40. Eats every damage over time on both fighters: 14% healed for each. |
| 7354 | Ragglesnout | Quill Ambush | physical | P55; as your first move after entering the ring P135. |
| 6910 | Revelosh | Forked Lightning | storm | P50, and one more bolt of P30 for every different ailment on the target, up to 4. |
| 7795 | Velratha | Crashing Wave | frost | P60. Right after a move that healed you, P125. |
| 7275 | Sezz'ziz | Shadow Renewal | shadow | Heals 10% a turn for 4 turns. Used again while it runs, all that is left heals at once and hits the enemy for as much. |
| 13596 | Rotgrip | Death Roll | physical | P60. On a target that is stunned, asleep or can't switch: P120, and half of it heals you. |
| 5720 | Weaver | Acid Weave | nature | P55, poison 5% for 3 turns. On a poisoned target: P75 and its defense drops by two stages. |
| 9319 | Grebmar | Punishing Pummel | physical | P60. If the target's last move had a cooldown, it lasts 2 turns longer and the target is stunned half the time. |
| 9027 | Gorosh | Crowd Favorite | physical | P50, plus 25 for every different move you used since entering the ring; then the crowd wants a new show. |
| 9041 | Stilgiss | Shatter the Ward | frost | P55. Breaks your own shield or guard and throws what is left of it at the enemy, one and a half times. |
| 9196 | Omokk | Knock Away | physical | P65. Right after a move without damage: P95, and a random member of its team has to take its place. |
| 9237 | Voone | Snap Kick | physical | P40, cooldown 1. After a damaging move: 35% stun. After one without damage: P75. |
| 10268 | Gizrul | Scent of Blood | physical | P45, plus 20 for every quarter of its health the target has lost, and 30% of the damage heals you. |
| 10430 | The Beast | Flamebreak | fire | P60. A burning target is thrown out of the ring, and the fire jumps to its replacement at full length. |
| 11488 | Ravenoak | Ferra's Charge | physical | P50. Right after a damaging move the bear Ferra charges too: P50 and 40% stun. |
| 11261 | Krastinov | Bad Medicine | physical | P55. Everything harmful on you moves over to the target. |
| 10507 | The Ravenian | Sundering Cleave | physical | P55, defense down one stage. If its defense was already lowered: P90, and a waiting enemy takes half. |
| 10811 | Galford | Burning Archives | fire | P60. A burning target always skips its next turn, and its burn starts over. |
| 10435 | Barthilas | Draining Blow | shadow | P65. Steals the target's raised stats; if there are none, 40% of the damage heals you. |
| 10439 | Ramstein | Knockout | physical | P65. As the third damaging move in a row: P100 and always a stun. |

## E. Reinforcements and relay: something fights on for the team, also when you switch
Counterplay: helpers can be driven off by hits, ground effects run out, a banner falls to a dispel.

| npc | boss | move | element | what it does |
|---|---|---|---|---|
| 5775 | Verdan | Grasping Vines | nature | P35. Vines on the enemy side for 5 turns: every enemy that leaves or enters the ring loses 12%. |
| 645 | Cookie | Cookie's Stew | physical | A pot for 4 turns: whoever fights for you heals 12% at the start of each turn. |
| 3927 | Nandos | Lupine Horror | physical | A worgen beast bites for P35 on each of your turns until your side has been hit twice. |
| 1666 | Kam Deepfury | Prison Riot | physical | P40, and every living companion waiting on your side throws in a punch of P20. |
| 7361 | Grubbis | Sic 'em, Chomper | physical | P35. The basilisk lurks for 4 turns: it bites for P80 when the enemy switches or heals, at the latest when time is up. |
| 7079 | Fallout | Irradiated Ground | nature | P35. For 4 turns the enemy side loses 5% a turn, and 5% more every time someone enters. |
| 6168 | Roogug | Stone Rumbler | physical | An elemental steps in front of your team: it takes the next hit whole, then smashes for P70. |
| 4424 | Thorncurse | Chain Heal | nature | Heals you 25%, then the most wounded waiting companion 20%; the next one to enter also gets a shield of 15%. |
| 4420 | Ramtusk | Battle Shout | physical | P30. For 4 turns whoever fights for you deals 25% more damage. |
| 3974 | Loksey | Release the Hounds | physical | P30. The next 3 damaging moves of your team are followed by a hound: P30 and a bleed of 3% for 2 turns. |
| 6906 | Baelog | The Lost Dwarves | physical | A dwarf helps on each use: Olaf (20% shield for your team's fighter, stun 30%), Eric (P95), Baelog (P65, defense of the target down one stage). |
| 7206 | Stone Keeper | Sand Storm | storm | P40. For 3 turns every enemy move misses one time in four. |
| 8127 | Antu'sul | Healing Ward | nature | A ward heals whoever fights for you by 14% a turn for 4 turns; two hits on your side destroy it. |
| 7271 | Zum'rah | Raise the Dead | shadow | A skeleton for every fainted companion on either side, at least 2 and at most 4, strikes for P32. |
| 12236 | Vyletongue | Satyr's Exit | shadow | P45, then you slip out and the next companion takes your place in the smoke: the first hit on it misses. |
| 12225 | Celebras | Corrupted Treants | nature | Three treants: one strikes for P42 on each of your turns; if the enemy switches, all that are left strike at once. |
| 5719 | Morphaz | Wings of the Pair | physical | P50, then you make room: the next companion flies in and strikes at once for P55. |
| 9033 | Angerforge | Call for Reservists | physical | Only below 70% health: for 3 turns a medic heals your fighter 8% a turn and a reservist strikes for P35. |
| 9499 | Spazzring | One for the Road | physical | P45. A drink on the bar: the next companion you switch in heals 20% and enters with attack and defense up one stage. |
| 9039 | Doom'rel | The Seven | shadow | A ghost for each use: Anger'rel (P95), Seeth'rel (P65, target's attack down one stage), Gloom'rel (your attack up two stages), Doom'rel (P60, decay 7% for 3 turns). |
| 9938 | Magmus | Hall of Fire | fire | P35. For 3 turns every enemy move with a cooldown sets off a flame jet: 10% of its health. |
| 10596 | Smolderweb | Mother's Brood | nature | Three eggs hatch in 2 turns: each spiderling strikes for P40 and poisons. Every hit on your side squashes one egg. |
| 10220 | Halycon | Blood of My Mate | physical | P50. If you faint within 4 turns, the next companion enters with attack up two stages and strikes at once for P60. |
| 9568 | Wyrmthalak | Overlord's Guard | physical | Two guards for your team: each takes 60% of one hit and answers with P40. |
| 10264 | Solakar | Rookery Eggs | fire | P25. Three eggs on your side for the whole duel: each hit your team takes hatches a whelp that spits fire for P32. |
| 13280 | Hydrospawn | Hydrolings | frost | Two hydrolings strike for P25 each on your next 2 turns, then flow back and heal your fighter 8% each; a hit on your side removes one. |
| 11489 | Warpwood | Ironbark Protectors | nature | P45. Every living companion waiting on your side lends a protector: 8% shield each for 3 turns. |
| 14326 | Mol'dar | Mol'dar's Moxie | physical | P45. A tribute for the whole duel: the next 3 companions you switch in enter with a shield of 15%. |
| 14321 | Fengus | Fengus' Ferocity | physical | A tribute that waits as long as it takes: the next 4 damaging moves of your team deal 30% more. |
| 10433 | Blackpool | Blackpool's Banner | shadow | P45. For 4 turns healing on the enemy side is halved, and everyone who enters there decays for 5% over 3 turns. |
| 10504 | Alexei Barov | Barov Inheritance | shadow | P40, then the next companion takes your place and inherits your raised stats, shield and healing over time. |
| 11032 | Malor | Malor's Strongbox | physical | P40. A locked box, opened by the next companion you switch in: 30% healed, attack up two stages, or a shield of 30%. |
| 10997 | Willey | Risen Riflemen | physical | One more rifleman on each of your next 3 turns: P20, P35, P50. Stunning your fighter stops the volley. |
