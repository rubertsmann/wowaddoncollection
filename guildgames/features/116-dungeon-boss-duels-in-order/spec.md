# 116 Dungeon boss duels in order: spec

- Status: planned
- Created: 2026-12-11
- Target version: next GuildGames minor (with 114-117)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | split from [114](../114-dungeon-duels-at-the-meeting-stone/spec.md)

## Goal
A dungeon boss picked in the ring (115) is fought one after another: each boss only after the previous one is beaten; a companion duel against the boss's team (after 121's dialogue), tuned a bit higher than normal NPC duels.

## Background (what is known before this feature)
- 104 boss duels: the boss leads its own team (`leadEntry`), `NpcDuels.BOOST` (elite 1, rare 2, boss 4), trophies.
- 106 NPC dialogue: `NpcDialogue.Build`, `UI/NpcDialogueView.lua` (pages, then Fight).
- 101 `Duels.StartNpc(npc)`; 108 wounds between duels; 112 healing items.
- 114 data: boss npc id, name EN/DE, level, creature type, model id, rank, dungeon trash.

## Requirements
- R1 Order: a dungeon's bosses (114 order) are fought in sequence; a boss is open when every boss before it is beaten
  by this character. Progress per character per dungeon (`beaten = { npc = time }`); it never resets.
- R2 Start: 121's Fight button starts the duel against the open boss.
- R3 Team: the boss fights last in its own team as itself (its look, type, class-themed abilities as in 104), the rest
  are that dungeon's own trash creatures (elite), at the dungeon's levels (user: own level).
- R4 Tuning: dungeon fights a bit higher than normal NPC duels: a new boost tier `dungeon`: +5 arena levels for the
  boss, +2 for its team (a world-boss NPC is +4). Shown in DLvl.
- R5 Reward: first win per boss per character: coins (104 boss factor) and the trophy on the existing shelf; the win
  unlocks the next boss and opens 117's catch window. A loss changes nothing; rematch free.
- R6 Only out of combat, not while another duel or game runs (`NpcDuels.Refusal`).
- R7 The boss and its team count as found in the creature library (user, 114 decision).

## Non-goals
- Trash fights, timers, lockouts or resets. The catch (117).

## Design
- `Core/Minigames/DungeonRun.lua` (new, pure): `Open(key, npc)`, `Team(boss)`, `Finish`, progress, sanitize.
- `Core/Minigames/NpcDuels.lua` (changed): `BOOST.dungeon`, a dungeon boss as a DialogNpc from shipped data.
- `Core/Game/Duels.lua` (changed): start from the ring; `UI/DungeonRing.lua` (115) calls it.
- Data shape: `caught.dungeons[key] = { beaten = { [npc] = time } }` per character.
- Pure logic in `Core/Minigames/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [ ] T1 (M): `DungeonRun` pure: order, open/locked, team from dungeon data, boost, finish, sanitize; tests first.
- [ ] T3 (M): ring -> dialogue -> duel -> result back to the ring; trophy, coins, library.
- [ ] T4 (S): balance test: a same-level trained team can beat the first boss of Ragefire Chasm; no one-shots.
- [ ] T5 (S): docs, DE; in game: first Blackrock Spire boss, win, next boss opens.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a reload during the fight -> no progress for an unfinished duel, no double reward. T1.
2. RF2: a boss without a model or fieldable type in the data -> it still fights? decide: skipped is wrong (blocks the
   order) -> data guard in 114 forbids it. T1.
3. RF3: progress saved by an older build / garbage -> sanitized, order intact. T1.
4. RF4: rewards twice by clicking Fight twice -> one session only. T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [ ] Protocol: unchanged (local only), to confirm in build.
- [ ] Stored data: see Design "Data shape"; older builds must drop unknown keys (check the `SanitizePersisted` in use).
- [x] Trust model: n/a: no peer data.
- [ ] Localization: only ids/keys stored; texts EN/DE through `Text[...]`; boss names from the shipped data per language.
- [ ] Load order: new files placed after the modules they use (named in Design).
- [ ] Packaging: no dev tool shipped; `features/` ignored; `tools/pipeline.json` `ship` unchanged.
- [ ] UI layout: `docs/ui-rules.md` (no overlap, icons first with tooltips, particles for actions), overlap test.
- [ ] 3D models: through `UI/ModelView.lua` / `PetView.Portrait`.
- [ ] Tests: listed in Tasks.
- [ ] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: every boss is fought one after another, each only after the previous is beaten; a dialogue like the
  NPC bosses before the fight; dungeon bosses tuned a bit higher than normal. (user)
- 2026-12-11: tuning: boss +5 arena levels, its team +2. (user)
- 2026-12-11: the dialogue moved to 121 (user: split the features further). (user)
- 2026-12-11: progress never resets; rematches stay free. (user)
- 2026-12-11: enemies at the dungeon's own level. (user, from 114)

## Open questions
- none
