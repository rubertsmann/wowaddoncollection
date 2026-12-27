# 201 worklist: what is missing, one by one

Tick here while working. Lines and move numbers live in [bosses_dungeons.lua](bosses_dungeons.lua) and [bosses_overworld.lua](bosses_overworld.lua) only; `luajit features/201-new-forever-dungeons-and-boss-dialogue/check.lua balance` (from `guildgames/`) checks them. Steps S1-S6 of a dungeon are explained in [spec.md](spec.md).

A tick means built (dev build only). Types come from the client; a `?` marks a stand-in. **new** = own legendary, everything else is an existing catalog skill.

Order of work: B overworld bosses, then A1 to A9. The skills of the shipped bosses are in feature 197 ([shipped_skills.lua](../197-boss-moves-that-prepare-and-combine/shipped_skills.lua)).

## Overview

| # | Dungeon | Level | Main | Optional | Rare | Last two (new legendary moves) |
|---|---|---|---|---|---|---|
| A1 | Hall of Thanes | 13-18 | 4 | 0 | 0 | Plunder (Grave Robber's Haul), Durgen Dirgehammer (Funeral Dirge) |
| A2 | Ruins of Lordaeron | 15-22 | 6 | 0 | 1 | Bjork (Spellbreaker's Shell), Rath'mael (Pyre of Lordaeron) |
| A3 | Excavation Site: Wetlands | 24-29 | 3 | 1 | 0 | Shadetooth (Infected Maw), Relic Guardian (Archive Lockdown) |
| A4 | City of Dalaran | 28-33 | 7 | 0 | 1 | Fel Ancient (Fel Timbers), Shade of the Archmage (Bounding Mana) |
| A5 | The Drowned City | 35-40 | 5 | 1 | 3 | Deathless Marrow (Drink the Marrow), Min'loth the Serpent (Serpent's Deluge) |
| A6 | Krol'dok Stronghold | 40-45 | 6 | 0 | 1 | Bossman Toof (Bossman's Beating), Overlord Mugg (Mugg's Fury) |
| A7 | Alcaz Prison | 48-53 | 5 | 0 | 0 | The Questioner (The Last Question), Blazeroar (Roar of the Blaze) |
| A8 | Blackmaw Hold | 55-60 | 7 | 0 | 5 | Blackmaw Behemoth (Behemoth's Quake), Unbound Spirit (Spirit Unbound) |
| A9 | The Shaper's Terrace | 58-60 | 9 | 1 | 1 | Vitrix (Crystal Venom), Nanaya (Assimilation) |

## B. First: overworld bosses

- [x] `BossSkill` mechanism in (spec T1)
- [x] skills and lines of all 25 in (T2)
- [ ] checked in game

None of the 172 shipped bosses and none of the new ones above has an outdoor spawn in QuestieDB 1.1.17. These bosses stand outdoors as separate npcs. Lady Sylvanas (10181) and Archimonde (17968) already have lines.

### World bosses

| Done | Boss | npc | Where | Type | Existing skill |
|---|---|---|---|---|---|
| [ ] | Azuregos | 6109 | Azshara | dragonkin | Mana Shield (arcane, common) |
| [ ] | Spirit of Azuregos | 15481 | Azshara | dragonkin | Blink (arcane, common) |
| [ ] | Lord Kazzak | 12397 | Blasted Lands | demon | Soul Rend (shadow, epic) |
| [ ] | Ysondre | 14887 | the four dream portals | dragonkin | Static Spark (storm, common) |
| [ ] | Lethon | 14888 | the four dream portals | dragonkin | Dread (shadow, common) |
| [ ] | Emeriss | 14889 | the four dream portals | dragonkin | Spore Cloud (nature, common) |
| [ ] | Taerar | 14890 | the four dream portals | dragonkin | Mirror Image (arcane, common) |
| [ ] | Prince Skaldrenox | 15203 | Silithus | elemental | Inferno (fire, epic) |
| [ ] | High Marshal Whirlaxis | 15204 | Silithus | elemental | Gust (storm, common) |
| [ ] | Baron Kazum | 15205 | Silithus | elemental | Body Slam (physical, rare) |
| [ ] | Lord Skwol | 15305 | Silithus | elemental | Glacial Grip (frost, rare) |
| [ ] | Emissary Roman'khan | 14862 | Silithus | humanoid | Double Swipe (physical, common) |
| [ ] | Twilight Corrupter | 15625 | Duskwood | demon | Nightmare (shadow, rare) |
| [ ] | Anachronos | 15192 | Tanaris | dragonkin | Counterspell (arcane, rare) |

### Outdoor twin of a dungeon name

| Done | Boss | npc | Where | Type | Existing skill |
|---|---|---|---|---|---|
| [ ] | Scarlet Executioner | 1841 | Western Plaguelands | humanoid | Finishing Blow (physical, epic) |

### Faction leaders with boss rank

| Done | Boss | npc | Where | Type | Existing skill |
|---|---|---|---|---|---|
| [ ] | Archbishop Benedictus | 1284 | Stormwind | humanoid | Holy Nova (holy, rare) |
| [ ] | Varimathras | 2425 | Undercity | demon | Hex (shadow, common) |
| [ ] | King Magni Bronzebeard | 2784 | Ironforge | humanoid | Thunderclap (storm, rare) |
| [ ] | Cairne Bloodhoof | 3057 | Thunder Bluff | humanoid | Oakhide (nature, common) |
| [ ] | Arch Druid Fandral Staghelm | 3516 | Darnassus | humanoid | Entangle (nature, common) |
| [ ] | Thrall | 4949 | Orgrimmar | humanoid | Chain Lightning (storm, rare) |
| [ ] | Lady Jaina Proudmoore | 4968 | Theramore | humanoid | Hailstorm (frost, rare) |
| [ ] | High Tinker Mekkatorque | 7937 | Ironforge | humanoid | Static Charge (storm, common) |
| [ ] | Tyrande Whisperwind | 7999 | Darnassus | humanoid | Radiant Spark (holy, common) |
| [ ] | Vol'jin | 10540 | Orgrimmar | humanoid | Gloom Strike (shadow, common) |

Left out, doubtful in Forever: Lord Kazzak 278677 (spawns in starter zones, likely an event), Balnazzar 235843 (Eastern Plaguelands) and the Season of Discovery world bosses (211956, 218690, 219177, 232625, 228934 and others).


## A. Then: missing dungeons, by level

### A1. Hall of Thanes

Key `hallofthanes`, instance 3065 (Questie), zone 16919, level 13-18. Order: stated (first and last named by one guide; one guide counts only 3 bosses).

| Done | Boss | npc | Role | Type | Known abilities | Move |
|---|---|---|---|---|---|---|
| [x] | Faldrim Anvilmar | 261306 | main | undead | Anvilmar's Curse, Mind Blast | Hex (shadow, common) |
| [x] | Magmatus | 261316 | main | elemental? | area fire, Combust | Scorch (fire, rare) |
| [x] | Plunder | 261311 | main | elemental | knockback | **new: Grave Robber's Haul** (physical) |
| [x] | Durgen Dirgehammer | 261319 | main | humanoid | area fear, Rend, two stone golems | **new: Funeral Dirge** (physical) |

- [ ] S1 facts: types, models and German names from the client (`tools/forever_dungeons.py`; `?` = stand-in); order, levels and trash open
- [ ] S2 user confirms the list and the last two
- [x] S3 data generated
- [x] S4 skills assigned, two new moves built (EN + DE)
- [x] S5 dialogue in
- [ ] S6 checked in game (entrance, order, catch, book)

### A2. Ruins of Lordaeron

Key `ruinsoflordaeron`, instance 2999 (Questie), zone 16611, level 15-22. Order: two guides agree on Rath'mael last; some bosses roam or are summoned, so the one before is a choice.

| Done | Boss | npc | Role | Type | Known abilities | Move |
|---|---|---|---|---|---|---|
| [x] | Witherfang | 250483 | main | beast | Leech Poison, broodlings | Sapping Roots (nature, rare) |
| [x] | The Baron | 250660 | main | undead | Knock Away, stun | Body Slam (physical, rare) |
| [x] | Viktor the Vile | 256035 | main | undead | event at the campfire, undead waves | Gloom Strike (shadow, common) |
| [x] | The Abandoned | 250631 | main | undead | Frost Nova, Chill, Drain Life | Glacial Grip (frost, rare) |
| [x] | Lordaeron Captain | 255699 | rare | undead? | unknown | Sunder Armor (physical, rare) |
| [x] | Bjork | 256097 | main | undead | short Anti-Magic Shield, roams | **new: Spellbreaker's Shell** (shadow) |
| [x] | Rath'mael | 250657 | main | undead | Flamestrike; a necromancer gathering power | **new: Pyre of Lordaeron** (fire) |

- [ ] S1 facts: types, models and German names from the client (`tools/forever_dungeons.py`; `?` = stand-in); order, levels and trash open
- [ ] S2 user confirms the list and the last two
- [x] S3 data generated
- [x] S4 skills assigned, two new moves built (EN + DE)
- [x] S5 dialogue in
- [ ] S6 checked in game (entrance, order, catch, book)

### A3. Excavation Site: Wetlands

Key `excavationsite`, instance 2998 (Questie), zone 16732, level 24-29. Order: numbered by one guide, no last boss named.

| Done | Boss | npc | Role | Type | Known abilities | Move |
|---|---|---|---|---|---|---|
| [x] | Saltspine | 260322 | main | beast | Tendon Rip, Dust Storm | Hamstring (physical, common) |
| [x] | Highland Horror | 260808 | optional | beast? | unconfirmed | Dread (shadow, common) |
| [x] | Shadetooth | 260325 | main | beast | Infected Wound, Terrifying Roar | **new: Infected Maw** (nature) |
| [x] | Relic Guardian | 260326 | main | elemental | Thunderclap; wakes at the Archival Panel | **new: Archive Lockdown** (storm) |

- [ ] S1 facts: types, models and German names from the client (`tools/forever_dungeons.py`; `?` = stand-in); order, levels and trash open
- [ ] S2 user confirms the list and the last two
- [x] S3 data generated
- [x] S4 skills assigned, two new moves built (EN + DE)
- [x] S5 dialogue in
- [ ] S6 checked in game (entrance, order, catch, book)

### A4. City of Dalaran

Key `dalaran`, instance 2959 (Questie), zone 16544, level 28-33. Order: last boss stated; the guides disagree on the first (Atrexis or the Anomaly) and on 8 to 10 bosses.

| Done | Boss | npc | Role | Type | Known abilities | Move |
|---|---|---|---|---|---|---|
| [x] | Atrexis the Grave Knight | 247126 | main | humanoid | raises skeletons, disarm, Unholy Frenzy, Thrash | Life Tap (shadow, common) |
| [x] | Arcane Anomaly | 245999 | main | elemental | Focal Blast sweeps the room | Arcane Bolt (arcane, common) |
| [x] | Arcanic Enigma | 246016 | main | elemental | Mana Phantoms, Arcane Manalings, Silence | Mirror Image (arcane, common) |
| [x] | Unstable Sentinel | 246017 | main | elemental | Malfunction (wide area) | Static Charge (storm, common) |
| [x] | Mana Devourer | 246008 | main | demon | Debilitate drains mana | Siphon (shadow, common) |
| [x] | Lyn the Ignored | 247032 | rare | humanoid | Curse of Thorns, Raise Dead; hidden | Thorn Lash (nature, common) |
| [x] | Fel Ancient | 246003 | main | giant | Entangle, Fel Timbers | **new: Fel Timbers** (shadow) |
| [x] | Shade of the Archmage | 246020 | main | elemental | Bounding Mana, Mass Polymorph, Evocation | **new: Bounding Mana** (arcane) |

- [ ] S1 facts: types, models and German names from the client (`tools/forever_dungeons.py`; `?` = stand-in); order, levels and trash open
- [ ] S2 user confirms the list and the last two
- [x] S3 data generated
- [x] S4 skills assigned, two new moves built (EN + DE)
- [x] S5 dialogue in
- [ ] S6 checked in game (entrance, order, catch, book)

### A5. The Drowned City

Key `drownedcity`, instance 2970 (Questie), zone 16550, level 35-40. Order: first and last stated; the middle may be done freely, so the one before the last is a choice.

| Done | Boss | npc | Role | Type | Known abilities | Move |
|---|---|---|---|---|---|---|
| [x] | Zul'Alai | 258905 | main | undead | Monstrous Slam, Rotted Strike, Undying Oath, enrage at 30% | Finishing Blow (physical, epic) |
| [x] | Var'Taka | 258924 | main | humanoid | Harpoon, Arcing Smash, two priestesses | Double Swipe (physical, common) |
| [x] | Primeval Elemental | 263886 | optional | elemental? | Waterbolt, Freeze Water; hidden | Chilling Mist (frost, common) |
| [x] | Captain Dreadrise | 260042 | main | humanoid | Abyssal Bubble, Waterbolt Volley | Ice Lance (frost, rare) |
| [x] | "Pyromancer" Braxton | 260468 | rare | humanoid | unknown | Cinder Toss (fire, common) |
| [x] | Umbra | 264172 | rare | humanoid | with five Saltscale Murlocs | Shadow Step (shadow, rare) |
| [x] | Gill | 264177 | rare | humanoid | throws dynamite | Smoke Screen (fire, common) |
| [x] | Deathless Marrow | 260202 | main | undead? | Bloodbolt, waves of adds | **new: Drink the Marrow** (shadow) |
| [x] | Min'loth the Serpent | 260243 | main | humanoid | two phases (troll, then serpent): Drench, Deluge, Poison, Fear | **new: Serpent's Deluge** (frost) |

- [ ] S1 facts: types, models and German names from the client (`tools/forever_dungeons.py`; `?` = stand-in); order, levels and trash open
- [ ] S2 user confirms the list and the last two
- [x] S3 data generated
- [x] S4 skills assigned, two new moves built (EN + DE)
- [x] S5 dialogue in
- [ ] S6 checked in game (entrance, order, catch, book)

### A6. Krol'dok Stronghold

Key `kroldok`, instance 3039 (Questie), zone 16842, level 40-45. Order: first and last stated; Toof before the last by numbering only, one guide leaves Toof out.

| Done | Boss | npc | Role | Type | Known abilities | Move |
|---|---|---|---|---|---|---|
| [x] | Slavecrusher Grox | 258966 | main | humanoid | Bloodlust, Knockdown, Force Compliance | Headbutt (physical, common) |
| [x] | Twilight Commander Zarmok | 258972 | main | humanoid | Rending Whirl | Rending Bite (physical, rare) |
| [x] | War Handler Ashka | 259281 | main | humanoid | two wolves, Command: Kill | Taunt (shadow, rare) |
| [x] | Nar'gurk | 258964 | main | humanoid | Convert (mind control), Shadow Bolt Volley, three adds | Nightmare (shadow, rare) |
| [x] | Kroog | 262716 | rare | humanoid | unknown | Toughen Hide (physical, common) |
| [x] | Bossman Toof | 264773 | main | humanoid | Mortal Strike, Thunderclap, Demoralizing Shout, waves of brutes | **new: Bossman's Beating** (physical) |
| [x] | Overlord Mugg | 258968 | main | humanoid | Crushing Slam, Mugg's Fury | **new: Mugg's Fury** (physical) |

- [ ] S1 facts: types, models and German names from the client (`tools/forever_dungeons.py`; `?` = stand-in); order, levels and trash open
- [ ] S2 user confirms the list and the last two
- [x] S3 data generated
- [x] S4 skills assigned, two new moves built (EN + DE)
- [x] S5 dialogue in
- [ ] S6 checked in game (entrance, order, catch, book)

### A7. Alcaz Prison

Key `alcazprison`, instance 2994 (Questie), zone 16620, level 48-53. Order: one guide's list, called kill order.

| Done | Boss | npc | Role | Type | Known abilities | Move |
|---|---|---|---|---|---|---|
| [x] | Overseer Wrex | 255391 | main | humanoid | unknown | Sunder Armor (physical, rare) |
| [x] | Tidemistress Ca'zass | 255997 | main | humanoid | unknown | Hailstorm (frost, rare) |
| [x] | Katerina the Cleaner | 257016 | main | humanoid | unknown | Venom Fang (nature, common) |
| [x] | The Questioner | 256236 | main | humanoid | unknown | **new: The Last Question** (shadow) |
| [x] | Blazeroar | 255702 | main | dragonkin | unknown | **new: Roar of the Blaze** (fire) |

- [ ] S1 facts: types, models and German names from the client (`tools/forever_dungeons.py`; `?` = stand-in); order, levels and trash open
- [ ] S2 user confirms the list and the last two
- [x] S3 data generated
- [x] S4 skills assigned, two new moves built (EN + DE)
- [x] S5 dialogue in
- [ ] S6 checked in game (entrance, order, catch, book)

### A8. Blackmaw Hold

Key `blackmawhold`, instance 2974 (Questie), zone 16554, level 55-60. Order: one guide's list, called kill order.

| Done | Boss | npc | Role | Type | Known abilities | Move |
|---|---|---|---|---|---|---|
| [x] | Withermaw | 247195 | main | beast | unknown | Toxic Cloud (nature, rare) |
| [x] | Impaan the Imprisoner | 247206 | main | demon | unknown | Entangle (nature, common) |
| [x] | Elder Shaman Bloodmane | 247209 | main | beast | Purge | Chain Lightning (storm, rare) |
| [x] | Bonesnout the Unbroken | 247198 | main | undead | unknown | Counter Stance (physical, rare) |
| [x] | Varrox Bleakhoof | 247234 | main | demon | unknown | Ice Shard (frost, common) |
| [x] | Mopes | 247412 | rare | demon | unknown | Snowball (frost, common) |
| [x] | Tunnelweb Matriarch | 250034 | rare | beast | unknown | Spore Cloud (nature, common) |
| [x] | Moontouched Wanderer | 269104 | rare | beast | unknown | Radiant Spark (holy, common) |
| [x] | Gortek the Apprentice | 269111 | rare | beast | unknown | Shock Jolt (storm, common) |
| [x] | Sabella No-Eyes | 269151 | rare | beast | unknown | Gust (storm, common) |
| [x] | Blackmaw Behemoth | 247207 | main | beast | unknown | **new: Behemoth's Quake** (physical) |
| [x] | Unbound Spirit | 247231 | main | elemental | unknown | **new: Spirit Unbound** (nature) |

- [ ] S1 facts: types, models and German names from the client (`tools/forever_dungeons.py`; `?` = stand-in); order, levels and trash open
- [ ] S2 user confirms the list and the last two
- [x] S3 data generated
- [x] S4 skills assigned, two new moves built (EN + DE)
- [x] S5 dialogue in
- [ ] S6 checked in game (entrance, order, catch, book)

### A9. The Shaper's Terrace

Key `shapersterrace`, instance 3001 (Questie), zone 16667, level 58-60. Order: Nanaya last in every list; the four crystal bosses are called by panel, so their order and the one before the last are a choice.

| Done | Boss | npc | Role | Type | Known abilities | Move |
|---|---|---|---|---|---|---|
| [x] | Titanosaur | 253201 | optional | beast | fear, knockback | Body Slam (physical, rare) |
| [x] | Tor'Rel | 261811 | main | beast? | fights beside Izha'Rel (npc 253218, Frost Shock); enrages at 30% | Frostbite (frost, common) |
| [x] | Thunderhoof | 261812 | main | beast | unknown | Thunderclap (storm, rare) |
| [x] | Venomridge | 261813 | main | beast | unknown | Venom Fang (nature, common) |
| [x] | Direhorn Matriarch | 262127 | main | beast | unknown | Oakhide (nature, common) |
| [x] | King Op | 261993 | rare | beast | unknown | Rake (physical, common) |
| [x] | Cinder | 261974 | main | beast | red crystal; Conflagration | Heat Wave (fire, rare) |
| [x] | Snowtalon | 262297 | main | beast | blue crystal; Frost Nova | Shatter (frost, rare) |
| [x] | Bolt | 262081 | main | beast | yellow crystal | Cyclone (storm, rare) |
| [x] | Vitrix | 272561 | main | beast | green crystal; Poison Shock | **new: Crystal Venom** (nature) |
| [x] | Nanaya | 261809 | main | giant | Pillar of Assimilation; the last keeper of the terrace | **new: Assimilation** (arcane) |

- [ ] S1 facts: types, models and German names from the client (`tools/forever_dungeons.py`; `?` = stand-in); order, levels and trash open
- [ ] S2 user confirms the list and the last two
- [x] S3 data generated
- [x] S4 skills assigned, two new moves built (EN + DE)
- [x] S5 dialogue in
- [ ] S6 checked in game (entrance, order, catch, book)

## C. New raids (locked with the other raids; no lines or moves planned yet)

- [ ] Barrow Deeps (zone 16871, instance 3052, 10 players): Chillhowl, Elder Tangleclaw, Khalith the Dreadspinner, Well of Sorrow, Amethrax, Ravus and Darlissa, Del'lynar Songwood, Sonya Darkhallow (last), Umbrinoth (optional). QuestieDB has no npc ids for them.
- [x] Hyjal Summit (zone 16597, instance 2981, 20 players): Bandalar 249790, Ancient of Decay 250076, Time-Lost Battalion (no id), Sylvestris Dusksong 257638, Old Gloomlurker 250070, Gharalis 250075, Kathris 250077, Anara Chillwind 249787, Elder Minderel (no id), Tracker Stillwind 250074, Council of Thorns (ids unclear), Nythus 250078, The Wild King (last, no id). **Built for the dev copy; the data file has all 13 bosses and the order used. In-game checks open.**

Not in Forever as far as we can tell (Season of Discovery leftovers in QuestieDB): Demon Fall Canyon, Tainted Scar, Burning of Andorhal, Karazhan Crypts, Scarlet Enclave.

## D. Shipped dungeons whose bosses still use the generic lines (later, one dungeon at a time)

- [ ] Ragefire Chasm (4): Oggleflint, Taragaman the Hungerer, Jergosh the Invoker, Bazzalan
- [ ] Wailing Caverns (8): Kresh, Lady Anacondra, Lord Cobrahn, Lord Pythas, Skum, Lord Serpentis, Verdan the Everliving, Mutanus the Devourer
- [ ] The Deadmines (7): Rhahk'Zor, Sneed, Gilnid, Mr. Smite, Captain Greenskin, Cookie, Edwin VanCleef
- [ ] Shadowfang Keep (8): Rethilgore, Razorclaw the Butcher, Baron Silverlaine, Commander Springvale, Odo the Blindwatcher, Fenrus the Devourer, Wolf Master Nandos, Archmage Arugal
- [ ] Blackfathom Deeps (8): Ghamoo-ra, Lady Sarevess, Gelihast, Lorgus Jett, Baron Aquanis, Old Serra'kis, Twilight Lord Kelris, Aku'mai
- [ ] The Stockade (6): Targorr the Dread, Kam Deepfury, Hamhock, Bazil Thredd, Dextren Ward, Bruegal Ironknuckle
- [ ] Gnomeregan (5): Grubbis, Viscous Fallout, Electrocutioner 6000, Crowd Pummeler 9-60, Mekgineer Thermaplugg
- [ ] Razorfen Kraul (6): Roogug, Aggem Thorncurse, Death Speaker Jargba, Overlord Ramtusk, Agathelos the Raging, Charlga Razorflank
- [ ] Scarlet Monastery (8): Interrogator Vishas, Bloodmage Thalnos, Houndmaster Loksey, Arcanist Doan, Herod, High Inquisitor Fairbanks, Scarlet Commander Mograine, High Inquisitor Whitemane
- [ ] Razorfen Downs (5): Tuten'kash, Mordresh Fire Eye, Glutton, Ragglesnout, Amnennar the Coldbringer
- [ ] Uldaman (8): Revelosh, Baelog, Ironaya, Obsidian Sentinel, Ancient Stone Keeper, Galgann Firehammer, Grimlok, Archaedas
- [ ] Zul'Farrak (8): Antu'sul, Theka the Martyr, Witch Doctor Zum'rah, Hydromancer Velratha, Gahz'rilla, Nekrum Gutchewer, Shadowpriest Sezz'ziz, Chief Ukorz Sandscalp
- [ ] Maraudon (8): Noxxion, Razorlash, Lord Vyletongue, Celebras the Cursed, Landslide, Tinkerer Gizlock, Rotgrip, Princess Theradras
- [ ] The Temple of Atal'Hakkar (8): Atal'alarion, Dreamscythe, Weaver, Jammal'an the Prophet, Morphaz, Hazzas, Avatar of Hakkar, Shade of Eranikus
- [ ] Blackrock Depths (19): High Interrogator Gerstahn, Lord Roccor, Houndmaster Grebmar, Gorosh the Dervish, Pyromancer Loregrain, Lord Incendius, Warder Stilgiss, Fineous Darkvire, Bael'Gar, General Angerforge, Golem Lord Argelmach, Hurley Blackbreath, Phalanx, Ribbly Screwspigot, Plugger Spazzring, Ambassador Flamelash, Doom'rel, Magmus, Emperor Dagran Thaurissan
- [ ] Blackrock Spire (14): Highlord Omokk, Shadow Hunter Vosh'gajin, War Master Voone, Mother Smolderweb, Urok Doomhowl, Quartermaster Zigris, Gizrul the Slavener, Halycon, Overlord Wyrmthalak, Pyroguard Emberseer, Solakar Flamewreath, Warchief Rend Blackhand, The Beast, General Drakkisath
- [ ] Dire Maul (16): Zevrim Thornhoof, Hydrospawn, Lethtendris, Alzzin the Wildshaper, Tendris Warpwood, Illyanna Ravenoak, Magister Kalendris, Immol'thar, Prince Tortheldrin, Guard Mol'dar, Stomper Kreeg, Guard Fengus, Guard Slip'kik, Captain Kromcrush, Cho'Rush the Observer, King Gordok
- [ ] Scholomance (13): Kirtonos the Herald, Jandice Barov, Rattlegore, Marduk Blackpool, Vectus, Ras Frostwhisper, Instructor Malicia, Doctor Theolen Krastinov, Lorekeeper Polkelt, The Ravenian, Lord Alexei Barov, Lady Illucia Barov, Darkmaster Gandling
- [ ] Stratholme (13): The Unforgiven, Hearthsinger Forresten, Timmy the Cruel, Malor the Zealous, Cannon Master Willey, Archivist Galford, Balnazzar, Baroness Anastari, Nerub'enkan, Maleki the Pallid, Magistrate Barthilas, Ramstein the Gorger, Baron Rivendare

172 bosses in total.
