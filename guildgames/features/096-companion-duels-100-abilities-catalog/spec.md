# 096 Companion duels: 100 abilities catalog: spec

- Status: done (in-game QA run; mirror balance accepted open; not committed)
- Created: 2026-12-09
- Target version: 1.6.0 (duels first ship in 1.5.0 with the 4 base moves)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | catalog: `Core/Minigames/DuelAbilities.lua`
- Depends on: 090 (engine), 091 (team message carries the moves). Used by: 097, 098.

## Goal
100 learnable duel abilities over 8 elements and 4 rarities, defined as data first (catalog.lua), then built into
the duel engine as reusable effect helpers.

## Requirements
- R1: `DuelAbilities.LIST` (`Core/Minigames/DuelAbilities.lua`; the design `catalog.lua` moved there at T6) defines 100 abilities: `id` (camelCase, final), `name`, `element` (8), `rarity`
  (40 common / 30 rare / 20 epic / 10 legendary), `power` (0..150, per hit), `accuracy` (50..100), `cooldown`
  (own turns), `effects` (closed vocabulary `EFFECTS`, exact fields), `description` (plain words). Every element has
  every rarity. Checked by `tests/test_duel_catalog.lua`.
- R2: Elements with creature-type matchups (`MATCHUPS`): resisted x0.75, weak x1.5; every element is the weakness
  of at least one type. Base moves are physical.
- R3: Cooldowns: an ability with cooldown N can be used again after N of the user's own turns; base moves have none.
- R4: Accuracy: a roll above accuracy misses (event `miss`); base moves never miss.
- R5: Every effect type of `EFFECTS` is one engine helper with its own event kind, in `DuelChecksum`, reset rules on
  switch documented (stages, block, guard, counter, charge reset; damage over time, sleep, silence, taunt stay on the
  duelist; field effects stay on the arena).
- R6: A companion has exactly 4 moves (start: Attack, Block, Defense Up, Attack Up). The duel menu shows those 4.
  They are shown and managed in a new AZEcaught view "Abilities" right of "Companion" (097 R4).
  The team message (091) carries each fighter's 4 move ids (`mv`); unknown ids or not exactly 4 distinct ids drop the
  fighter (the version gate makes this rare).
- R7: The catalog moves into the shipped code (`Core/Minigames/DuelAbilities.lua`) with `Text[...]` names and
  descriptions and German translations when its engine work starts; ids never change.
- R8: Balance (both sides played by `DuelBot` through the engine, `DuelBot.Simulate`; `tests/test_duel_balance.lua`):
  pure Attack trading stays at 3 to 5 hits per faint (`tests/test_duel.lua`); with abilities every rarity keeps at
  least 3 damaging turns per faint and at most 1.25 x the base moves' pace; the goal "no single ability wins more
  than 60% of its rarity's mirrors" is measured (`DUEL_BALANCE=full`) and not met yet (see Decisions).
- R9: Who can learn: an ability may carry `learners` (creature type names from `CREATURE_TYPES`, e.g. `"beast"`; the
  engine maps them to the companion's numeric `st.type` once on load); absent = every companion. 21 of 100 are bound: all 10 legendaries plus 11 signature epics/rares; every type 1-9 and 15 can learn at
  least one legendary; type 0 (unknown) learns only the 79 open ones. Learners may be widened after release, never
  narrowed. Checked by `tests/test_duel_catalog.lua`; enforced in Teach (097), on load and on the wire (T7).

- R10: Clean UI and motion: each element has an icon (8 `Interface\Icons\` paths, chosen at T6, checked in game)
  and a colour (094 R12); rarity is a border colour; abilities animate from their element and effects (094 R12), so
  no ability needs its own effect code; legendaries get the signature variant automatically.
## Non-goals
- Learning and the shop (097, 098). Crits, speed-based turn order, abilities that hit the whole team (teamHeal is the only team effect).

## Design
- Data: `Core/Minigames/DuelAbilities.lua` (data) registering into `DuelMoves` with one generic `resolve` that runs
  the `effects` list through the helpers (one `APPLY` helper per effect type).
- Engine (`Core/Minigames/Duel.lua`, `DuelMoves.lua`): per duelist `cd` (cooldowns), `status` (dot list, hot, sleep,
  stun, silence, taunt, shield, guard, counter, charge), per state `field`; turn start ticks damage/heal over time and
  durations; matchups and fields in `DamageAmount`.
- Stored: `roster[uid].mv` = the 4 move ids (absent = the base moves). Optional field, sanitized with the roster on load
  (unknown id or one the type can't learn -> the base move of that slot; a duplicate -> base move); no schema bump
  (`Store.SCHEMA` stays 4: older versions ignore the key, the 1.5.0 duel code reads only the base moves).
- Wire check: `Arena.SanitizeFighter` drops `mv`, so `DuelSession` validates it next to it: exactly 4 distinct known
  ids the fighter's `ty` may learn, else the team is refused (091 R7).
- Wire: fighter `mv` in the duel team message (091) only; the arena section does not carry it.

## Tasks
- [x] T1 (L): design the 100 abilities, the effect vocabulary, elements, matchups, rarities (catalog.lua). Verify: tests/test_duel_catalog.lua.
- [x] T2 (M): cooldowns + accuracy + matchups in the engine. Verify: test_duel "cooldown", "miss", "weak and resisted".
- [x] T3 (L): status effects: dot, hot, stun, selfStun, sleep, silence, taunt, cleanse, dispel. Verify: one test per effect.
- [x] T4 (M): shield, guard, counter, charge, pierce, multiHit, execute, lifesteal, recoil, selfDamage, sacrifice. Verify: one test per effect.
- [x] T5 (M): field, forceSwitch, teamHeal, bonusVsStatus, requires, resetCooldowns, noRepeat. Verify: one test per effect.
- [x] T6 (M): catalog -> `Core/Minigames/DuelAbilities.lua` with Text names, deDE, generic resolve, `CREATURE_TYPES` as a shared table (names -> ids resolved once, assert on an unknown name); catalog test moves to it. Verify: locale test, catalog test.
- [x] T7 (M): 4-move loadout from the companion (`roster[uid].mv`), team message `mv`, sanitizing (incl. R9: a move its type can't learn -> base move on load, fighter dropped on the wire). Verify: test_duel_session, store test.
- [x] T8 (M): balance simulations (R8), tune numbers in the catalog. Verify: balance tests. (simulation and pace test done; mirror tuning accepted open)
- [x] T9 (S): skill `guildgames-new-move` gets "add an ability to the catalog", the effect vocabulary and the `learners` rule (R9). Verify: dry run.
- [x] T10 (S): battle view shows element, cooldown left, misses, statuses and fields (with 094). Verify: in-game.
- [x] T11 (S): element icons and colours in `DuelAbilities.ELEMENTS`; every catalog ability gets a plan (094 T8). Verify: test "every ability has an effect plan"; icons in game.

## Review Focus
1. RF1: a companion whose 4 moves deal no damage (all replaced by utility) -> fights still end (turn limit), the learn dialog warns. Pinned by: T7, 097
2. RF2: sleep + a damage over time tick -> the tick does not wake it (only a hit does). Pinned by: T3
3. RF3: counter vs counter, lifesteal at full health, recoil that faints the user on the last hit (draw rule). Pinned by: T4
4. RF4: forceSwitch when the target has no one left to come in -> nothing happens, no error. Pinned by: T5
5. RF5: two clients with the same version compute the same statuses (checksum covers every status field). Pinned by: T3-T5
6. RF6: a peer sends a fighter of type 8 (critter) with `dragonfire` -> the fighter is dropped like an unknown id; a saved companion
   whose type can't learn a stored move (edited SavedVariables) gets the base move back in that slot. Pinned by: T7

## Cross-cutting checklist
- [x] UI layout: `docs/ui-rules.md` (no overlap: layout rects + overlap test per state; icons first, text in tooltips).
- [x] Protocol: fighter `mv` in the duel team message (part of 091's 2.3 if both ship together, else additive).
- [x] Stored data: `roster[uid].mv` optional, sanitized; no schema bump (decided 2026-12-10).
- [x] Trust model: move ids from peers checked against the catalog and the fighter's type (`learners`); numbers come from the catalog, never from the wire.
- [x] Localization: 100 names + descriptions in deDE at T6.
- [x] Load order: DuelAbilities after DuelMoves, before Duel.
- [x] Packaging: catalog.lua under features/ is not shipped (pipeline `ship`: toc, Bindings.xml, Core, Locales, UI, Libs, README.md).
- [x] Tests: catalog test now; effect tests per task.
- [x] Docs: doc.md lists every ability (a table written by a dev script `tools/` from `DuelAbilities` at T6, re-run on change).

## Decisions (user answers and design choices, newest last)
- 2026-12-09: user: cooldowns in turns (strong abilities wait 1-4 own turns; base moves none).
- 2026-12-09: user: 8 elements with strengths/weaknesses (x0.75 resisted, x1.5 weak).
- 2026-12-09: user: all effect kinds allowed: damage/heal over time, control, stat changes, special mechanics.
- 2026-12-09: user: 4 move slots per companion.
- 2026-12-09: user: 4 rarity tiers, 40/30/20/10.
- 2026-12-09: user (097 answer): a companion knows exactly 4 moves; learning replaces one, base moves too, nothing comes back.
- 2026-12-09: matchups: beast nature/fire, dragonkin fire/frost, demon shadow/holy, elemental storm/nature, giant physical/arcane, undead frost/holy, humanoid holy/shadow, critter arcane/physical, mechanical nature/storm (resists/weak).
- 2026-12-09: names are original or generic fantasy words; no copied names from other monster-battle games.
- 2026-12-10: user: the caught type counts: most abilities stay open to all, some only for certain types (replaces the
  097 answer "any companion can learn any ability"); which and how left to claude -> R9. Bound (type ids: 1 beast,
  2 dragonkin, 3 demon, 4 elemental, 5 giant, 6 undead, 7 humanoid, 8 critter, 9 mechanical, 15 aberration):
  legendaries earthshatter 4,5 | lastStand 1,7,8 | dragonfire 2 | absoluteZero 4,6 | wrathOfTheWilds 1 | riftCollapse 3,15 |
  deathMark 3,6 | soulSacrifice 3,6 | dawnbreaker 2,7 | wrathOfTheStorm 4,9; epics frenzy 1,3,8 | ironWall 5,9 | plagueBite 6,15 |
  darkPact 3 | layOnHands 7 | timeWarp 2,9,15 | ballLightning 4,9 | phoenixEmber 2,4; rares polymorph 2,7 | vampiricBite 1,6 |
  stampede 1,5. Commons are never bound (a fresh catch always has the full common pool).
- 2026-12-10: user: `learners` (and `MATCHUPS`, `LEARNER_TYPES`) name creature types as strings (`"beast"`), not ids:
  a mistyped string fails the catalog test, a mistyped enum constant would be a silent `nil` hole. One name -> id table
  `CREATURE_TYPES`; at T6 it becomes the shared `addon` table (AzeCaught `TYPE_TRAITS`, Arena, Runner may move to it).
  Only the catalog changes: the wire and saved data keep numeric `ty` / `st.type` and move ids.

- 2026-12-10: user (menu placement): a new view "Abilities" next to "Companion" in the AZEcaught panel shows and manages a companion's moves.
- 2026-12-10: user: clean UI is a priority: nothing may overlap, not even a little; icons first, text in tooltips (`docs/ui-rules.md`). Element icons/colours and animation from element + effects (R10).
- 2026-12-10: engine rules (claude, from R3-R5): statuses are one ordered list per duelist (`status`, entries
  `{ kind, turns?, pct?, hp?, share?, move? }`, the shape the 094 plate already reads). Turn start of a side (its active
  duelist): block, guard and counter end; the side's own field ticks; shield ticks; damage and heal over time tick (a
  dot can faint it: replacement first, then the turn); a stunned or sleeping duelist skips the turn (event `skip`);
  a charging one fires its charged move. Turn end of a side: its whole team's cooldowns tick, silence and taunt tick.
  So "cooldown N" = blocked for the next N own turns; "silence 2" = the next 2 own turns. A stun or sleep skips the
  turn automatically (no switch while asleep; the UI needs no "skip" button).
- 2026-12-10: switch out resets stages, block, guard, counter, charge, shield and stun; damage/heal over time, sleep,
  silence, taunt and cooldowns stay on the duelist (benched ones do not tick). One field at a time: a new one replaces
  the old; it ticks on the turns of the side that cast it.
- 2026-12-10: one accuracy roll per use (only below 100, so base moves roll nothing new); a miss does nothing but the
  cooldown still starts. Chance effects on the target roll once per hit landed (Wrath of the Storm: each hit 30%).
  Damage = base formula x matchup x field x (bonusVsStatus + execute bonus); then guard, block, shield, unless pierce
  (pierce also ignores the target's raised defense). Counter damage is not a hit (no counter of a counter); a dot
  tick never wakes a sleeper; Nightmare (requires targetAsleep) does not wake it.

- 2026-12-10: R8 measured (claude): base moves under the bots take 7.1 damaging turns per faint (blocks and boosts),
  so "3 to 5" holds only for pure Attack trading; the ability rule became "at least 3, at most 1.25 x the base pace"
  (common 7.13, rare 6.63, epic 6.61, legendary 3.74). Mirror shares: damage abilities beat utility ones (44 of 100
  above 60%, top Ball Lightning 84%; Taunt 5%, Soul Sacrifice 3%). The bot now skips moves that change nothing; a
  catalog tuning pass waits for the user's call.
- 2026-12-10: block, guard and counter end when the duelist acts again (or its turn is skipped), as the 094 block
  did; the plate keeps showing them until then.

## Open questions
- Mirror balance (R8): tune the catalog now (nerf the top damage abilities, buff utility), accept the gap for now, or
  judge balance by in-game play instead of bot mirrors? (asked at the QA stop)
