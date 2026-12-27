# 201 New Forever dungeons and boss dialogue: spec

- Status: verifying
- Created: 2026-12-26
- Target version: 1.23.0 (open-world bosses), 1.24.0 (the nine dungeons, not checked in the game), 1.25.0 (teams, Onyxia's Lair), 1.26.0 (Hyjal Summit)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Bring the 9 dungeons new in WoW Forever into the boss duels, one dungeon at a time, and give their bosses and the bosses
of the open world their own lines and a fitting move.

Plan files: [worklist.md](worklist.md) (the list to tick), [bosses_dungeons.lua](bosses_dungeons.lua) and
[bosses_overworld.lua](bosses_overworld.lua) (lines and moves), [check.lua](check.lua) (checks them against the addon).

## Requirements
- R1: Each of the 9 dungeons is recognised inside (instance id) and listed in the dungeon browser with its bosses in order.
- R2: The last two main bosses of a new dungeon each have an own new legendary move (18 in total).
- R3: Every other boss of a new dungeon (main, optional, rare) and every overworld boss uses an existing catalog skill
  as its first move. No new move is made for them.
- R4: Catching a new dungeon's boss gives the book of the move it used: its own book, or the existing skill's book.
- R5: All 67 planned dungeon bosses and 25 overworld bosses speak their own lines before and after a duel.
- R6: The shipped bosses follow the same rule through feature 197, which uses the mechanism built here (T1).
- R7: Every boss of the nine dungeons fights with a full team: five creatures of its dungeon, then the boss.
- R8: Onyxia's Lair is open in the browser and recognised inside; Onyxia has her own lines and a legendary move.
- R9: Hyjal Summit is open in the browser and recognised inside: 13 bosses in order, each with own lines and a full team of the
  raid's own creatures; the last two have an own legendary move, the others an existing skill.

## Non-goals
- Barrow Deeps: not in the browser yet; listed in worklist part C.
- Own lines for the 172 shipped bosses: worklist part D, not written yet.
- New effect types: the 18 moves use only effects that exist.

## Design
- **Which bosses count.** Main bosses in fighting order; optional and rare ones stand before the last two and never take
  a legendary. The shipped dungeons also list rares as bosses, so this matches.
- **Existing skill per boss.** New `Core/Data/BossSkillData.lua`: `[npc] = "ability id"` (hand-written, new TOC line before
  DuelAbilities). New `DuelAbilities.BossSkill(npc)`: the assigned skill, else the own boss move, else nil. The assigned
  skill wins, because shipped bosses keep a retired own move in the catalog (197). Callers that switch to `BossSkill`:
  `DungeonRun.Team`, `AzeCaught.DungeonCatch`, `UI/DungeonBrowser`, `UI/DungeonCatch`, `UI/DungeonDev`.
- **Overworld.** The boss lead that `NpcDuels` builds gets its `BossSkill` as the first move, the same way as `DungeonRun.Team`.
- **Only unrestricted common, rare and epic skills are assigned**, so a creature type that turns out different from the
  guess cannot break a boss. A skill is used once per dungeon at most.
- **New legendaries.** `DuelBossMoves.SIGNATURES[npc]` plus `SIGNATURES` in `tools/boss_move_data.py`; a boss with an
  assigned skill marks its own move `replaced` at load.
- **Dungeon data.** `Core/Data/ForeverDungeonData.lua`, kept by hand: per dungeon its bosses with facts, move or skill, and
  lines. At load it adds them to `DungeonData`, `BossSkillData`, `BossMoveData`, `DuelBossMoves` and `NpcDialogueData`;
  `Dungeons.INSTANCES` takes the instance ids from there. The generated `DungeonData.lua` stays as it is, because its tools
  read Wowhead Classic, which lacks these dungeons.
- **Facts.** Type, model, classification and both names come from the client's creature cache. `tools/forever_dungeons.py
  <WDB folder>` compares them again. `guess = true` marks a boss the client has not seen yet: its type and model are stand-ins.
- **All nine ship unchecked** (user decision for 1.24.0). `checked = true` only records that order, levels and instance id
  were seen in the game; a test refuses it while the dungeon still holds a stand-in.
- **Teams:** `trash` per dungeon in `ForeverDungeonData.lua`, 8 to 15 normal creatures; `DungeonRun.Team` draws five. Names and
  ids come from QuestieDB, models from the client cache (6) or a similar Classic creature (`guess = true`).
- **Onyxia's Lair** lives in the same file with four dragonkin (three from Wowhead Classic); its row in `Dungeons.RAIDS` is gone.
- **Hyjal Summit** is an entry like the others, with 21 kinds of trash. Two encounters are groups; each has one speaker as its
  boss, the others are named in the lines: Vaelorian for the Time-Lost Battalion, Elder Sendariel for the Council of Thorns.
- Data shape change: none in saved data. Message shape change: none (new move ids; duels already need the same version).

### The six steps of one dungeon (S1-S6 in the worklist)
1. S1 facts: order, creature type, model, level, German name per boss, and the trash for boss teams.
2. S2 the user confirms the boss list and the last two in the game. If the order changes, legendary and skill move with it.
3. S3 entry in `ForeverDungeonData.lua`.
4. S4 skills assigned, two moves built (EN + DE), balance test green.
5. S5 lines in the same entry.
6. S6 deploy, then the user's in-game run, then `checked = true`.

## Tasks (T4 to T12 are built for the dev build; S1 order and levels, S2 and S6 are the open checks in verify.md)
- [x] T1 (M): `BossSkillData` + `BossSkill`, callers, catch gives the right book. Verify: new `tests/test_boss_skill.lua`.
- [x] T2 (M, in-game check open): **overworld bosses first**: skills and lines of all 25, no facts missing. Verify: dialogue check,
  `/ggd npcdialog`, then in game with one world boss or faction leader.
- [x] T3 (M): data source: Hall of Thanes through the tools with Forever pages, else a dev command that notes npc id,
  type, level and model in game. Verify: complete DungeonData entry for A1.
- [x] T4 (L): A1 Hall of Thanes, S1-S6
- [x] T5 (L): A2 Ruins of Lordaeron
- [x] T6 (M): A3 Excavation Site: Wetlands
- [x] T7 (L): A4 City of Dalaran
- [x] T8 (L): A5 The Drowned City
- [x] T9 (L): A6 Krol'dok Stronghold
- [x] T10 (M): A7 Alcaz Prison
- [x] T11 (L): A8 Blackmaw Hold
- [x] T12 (L): A9 The Shaper's Terrace
- [x] T13 (S): doc.md, README, CHANGELOG
- [x] T14 (M): teams for the nine dungeons (R7)
- [x] T15 (M): Onyxia's Lair (R8)
- [x] T16 (L, in-game check open): Hyjal Summit (R9)

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a boss has neither own move nor assigned skill -> themed loadout, no book, no error. Pinned by: T1
2. RF2: the companion bag is full of the common skill's book -> the catch is kept. Pinned by: T1
3. RF3: Tor'Rel fights beside Izha'Rel (npc 253218) -> only one duel and one catch; Izha'Rel opens the same dialogue or
   none. Pinned by: T12
4. RF4: summoned or panel bosses (Viktor, the four crystals) and rares may be absent in a run -> the boss ring must not
   wait for them. Pinned by: T5, T12
5. RF5: a guessed instance id is wrong -> the dungeon is not recognised. Pinned by: S6 of each dungeon

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [ ] Protocol: unchanged; new move ids, duels need the same addon version already
- [ ] Stored data: no schema change; a book or companion that knows a new move survives through `CleanMoves`
- [ ] Trust model: n/a, no new peer data
- [ ] Localization: lines English only (existing rule); 18 move names and texts and the dungeon names EN + DE
- [ ] Load order: `BossSkillData.lua` in the TOC and in `PURE_FILES` before `DuelAbilities.lua` -> game restart
- [x] Packaging: `features/` and `tools/out/` stay out of the zip, `ForeverDungeonData.lua` is in it since 1.24.0
- [x] UI layout: browser with 28 instead of 19 dungeons, and 12 bosses in one dungeon: no overlap (test_forever_dungeons)
- [ ] 3D models: boss models through `UI/ModelView.lua`; Forever model ids checked in game
- [ ] Tests: `test_boss_skill.lua`; counts in `test_duel_catalog.lua` and `test_boss_signatures.lua` (one boss move per
  shipped boss) change on purpose
- [x] Docs: README, CHANGELOG, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-26 (user): only the last two bosses of a dungeon get a new legendary; every other boss an existing skill.
- 2026-12-26 (claude): "all of them" is read as the missing dungeons and the overworld bosses; the 172 shipped bosses are
  listed in part D.
- 2026-12-26 (claude): bosses, ids and zones come from QuestieDB 1.1.17, order from fan guides that disagree in places. All of
  it counts as unconfirmed until S2.
- 2026-12-26 (user): the last-two rule also holds for the shipped bosses; feature 197 is changed accordingly.
- 2026-12-26 (user): boss names and ids taken from QuestieDB may be committed, and shipped once checked in game.
- 2026-12-26 (user): the overworld bosses come first, then Hall of Thanes.
- 2026-12-26 (claude): after the user's goal "implement all open features" all nine are built at once for the dev build, with
  the planned order taken as S2. The stop after each dungeon is now the check that turns `checked` on.
- 2026-12-26 (user): all nine dungeons ship in 1.24.0 without the in-game checks, the six stand-in bosses included. This
  replaces "shipped once checked in game".
- 2026-12-26 (claude): the shop's boss book pick drops the pattern of the legendary days: with 56 boss books only 8 would
  ever have been offered.
- 2026-12-26 (user): the bosses of all nine dungeons get teams, with creature names and ids from QuestieDB; Onyxia's Lair
  becomes available. Dev copy first, no release yet.
- 2026-12-27 (user): Hyjal Summit is built with its trash creatures as the bosses' teams and with own lines. Instance id 2981
  read in game.
- 2026-12-27 (claude): Kathris follows Gharalis in the ring because she possesses him; order otherwise from fan guides.

## Open questions
- The one before the last is a choice in Ruins of Lordaeron, Dalaran, the Drowned City and the Shaper's Terrace, and
  rests on one guide's numbering elsewhere. (needs: user, S2 per dungeon)
- 7 of the 18 icons are not used in the addon yet: Spell_Shadow_AntiMagicShell, Ability_Druid_FerociousBite,
  Spell_Nature_ThunderClap, Ability_Warrior_SavageBlow, Ability_Warrior_InnerRage, Spell_Shadow_MindTwisting,
  Spell_Nature_SpiritWolf. (needs: game, `/ggd duel icons`)
