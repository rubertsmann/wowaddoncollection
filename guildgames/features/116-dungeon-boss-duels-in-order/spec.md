# 116 Dungeon boss duels in order: spec

- Status: verifying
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
- R4 Tuning: dungeon fights a bit higher than normal NPC duels: a new boost tier `dungeon`: +3 arena levels for the
  boss (was +5 until the boss got its own legendary move in 118), +2 for its team (a world-boss NPC is +4). Shown in DLvl.
- R5 Reward: first win per boss per character: coins (104 boss factor) and the trophy on the existing shelf; the win
  unlocks the next boss and opens 117's catch window. A loss changes nothing; rematch free.
- R6 Only out of combat, not while another duel or game runs (`NpcDuels.Refusal`).
- R7 The boss and its team count as found in the creature library (user, 114 decision).

## Non-goals
- Trash fights, timers, lockouts or resets. The catch (117).

## Design
- `Core/Minigames/DungeonRun.lua` (new, pure, after NpcDuels in the TOC and the test loader): `Progress`, `Next`,
  `Refusal` (boss / beaten / locked), `Team(npc)`, `Finish(npc, winner, now)`, `NoteTeam`, `SanitizePersisted`.
- `Core/Minigames/NpcDuels.lua` (changed): tier `dungeon` (a DialogNpc with `dungeon`), `BOOST.dungeon = 5`,
  `IsBoss` (world or dungeon boss: boss coins, trophy), `Team` hands a dungeon boss to `DungeonRun.Team`.
- `Core/Minigames/Dungeons.lua` (121): `DialogNpc` makes the boss an NPC of the duel.
- `UI/DungeonDialogue.lua` (121, changed): Fight checks `DungeonRun.Refusal`, then `Duels.StartNpc(npc)` (no change in
  `Core/Game/Duels.lua`: the NPC duel path runs it).
- `UI/NpcDuelButton.lua` (changed): the NPC duel's end calls `FinishDungeon` for a dungeon boss (team found, progress,
  "next is ..." line, the boss's after line, event `DUNGEON_CHANGED(key, index, first)` for 117).
- `UI/DungeonRing.lua` (changed): progress from `DungeonRun.Progress`.
- `Core/Minigames/AzeCaught.lua` (changed): `SanitizePersisted` calls `DungeonRun.SanitizePersisted`.
- Data shape: `caught.dungeons[key] = { beaten = { [npc] = time } }` per character.
- Pure logic in `Core/Minigames/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): `DungeonRun` pure: order, open/locked, team from dungeon data, boost, finish, sanitize; tests first.
- [x] T3 (M): ring -> dialogue -> duel -> result back to the ring; trophy, coins, library.
- [x] T4 (S): balance test: a same-level trained team can beat the first boss of Ragefire Chasm; no one-shots.
- [ ] T5 (S): docs, DE; in game: first Blackrock Spire boss, win, next boss opens. (docs, DE done; in game open)

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a reload during the fight -> no progress for an unfinished duel, no double reward. T1.
2. RF2: a boss without a model or fieldable type in the data -> it still fights? decide: skipped is wrong (blocks the
   order) -> data guard in 114 forbids it. T1.
3. RF3: progress saved by an older build / garbage -> sanitized, order intact. T1.
4. RF4: rewards twice by clicking Fight twice -> one session only. T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (local only; an NPC duel sends nothing).
- [x] Stored data: `caught.dungeons` (additive, no schema bump): older builds keep unknown `caught` keys untouched
  (their SanitizePersisted only rebuilds known keys); this build sanitizes it (`DungeonRun.SanitizePersisted`).
- [x] Trust model: n/a: no peer data.
- [x] Localization: only ids/times stored; 4 new chat lines EN/DE; boss names from the shipped data per language.
- [x] Load order: `Core\Minigames\DungeonRun.lua` after NpcDuels (calls into Dungeons only at run time).
- [x] Packaging: no dev tool shipped; `features/` ignored; `tools/pipeline.json` `ship` unchanged.
- [x] UI layout: no new window (the duel view and the ring as they are).
- [x] 3D models: the duel view's, from the shipped `disp`.
- [x] Tests: `tests/test_dungeon_run.lua` (6), `tests/test_dungeon_dialogue.lua`, `tests/test_dungeon_ring.lua`.
- [x] Docs: README, CHANGELOG (doc.md at done; no docs/status.md in GuildGames).

## Decisions (user answers and design choices, newest last)
- 2026-12-11: every boss is fought one after another, each only after the previous is beaten; a dialogue like the
  NPC bosses before the fight; dungeon bosses tuned a bit higher than normal. (user)
- 2026-12-11: tuning: boss +5 arena levels, its team +2. (user)
- 2026-12-11: boss +3 since it fights with its own boss move (118), about the same difficulty. (claude, DEVIATION)
- 2026-12-11: the dialogue moved to 121 (user: split the features further). (user)
- 2026-12-11: progress never resets; rematches stay free. (user)
- 2026-12-11: enemies at the dungeon's own level. (user, from 114)

- 2026-12-11: the boss fights at its own rank (elite in the data), not as a world boss: as a world boss a trained
  same-level team won 2 of 60 against Ragefire's first boss; at its own rank 13 of 60. (design, balance)
- 2026-12-11: the team is TEAM_LIMIT - 1 trash creatures (elite) + the boss, like a world boss NPC; a normal or elite
  NPC of level 16 fields 2 creatures, so dungeon bosses are much harder than those (to tune with the user). (design)
- 2026-12-11: one-shots from full health happen only from moves of power >= 85 (epic/legendary nukes) on both
  sides; that is the catalog's, not this feature's tuning. The balance test pins it. (design)
- 2026-12-11: a beaten boss cannot be fought again (the ring offers only the next one); a lost fight can be retried
  at once. (design)

## Open questions
- none
