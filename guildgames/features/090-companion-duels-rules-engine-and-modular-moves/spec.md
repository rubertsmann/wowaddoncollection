# 090 Companion duels: rules engine and modular moves: spec

- Status: done
- Created: 2026-12-09
- Target version: 1.5.0 (with 091-094; 095 may follow)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Part of: companion duels 090 (rules) -> 091 (live protocol) -> 092 (invite) -> 093 (team pick) -> 094 (battle view) -> 095 (items)

## Goal
A pure, deterministic turn-based fight between two teams of 1..6 companions, where every move is one registry entry
that can be added without touching the engine.

## Requirements
- R1: A duelist is built from the existing arena fighter snapshot (`Arena.Fighter`: `atk`, `def`, `spd`, `vit`, `al`)
  plus a duel health `hp`/`mhp` and a move list; nothing about the companion is changed by a duel.
- R2: A duel state holds both sides (team of 1..6, active slot, per duelist health, attack/defense stage -3..+3, block
  flag), the turn number, whose turn it is and the seed. Turns alternate; the side whose first duelist has the higher
  `spd` goes first (tie: the inviter).
- R3: An action is one of `move` (move id), `switch` (slot), `item` (item id, used by 095), `forfeit`. Every action
  but a free replacement uses the turn. `Duel.Apply(state, side, action)` returns the new state and a list of events
  (`hit`, `blocked`, `boost`, `block`, `faint`, `switch`, `item`, `win`), or `nil, reason` for an illegal action
  (not your turn, unknown move, fainted or same slot, used-up item).
- R4: When the active duelist faints its owner must pick a replacement (free, outside the turn order); with no
  duelist left the other side wins. Forfeit ends the duel at once for the other side.
- R5: Randomness only from `Duel.Random(seed, turn, index)` (seed = the fight id, like `Arena.Seed`), so both clients
  compute the same result from the same actions.
- R6: Moves are entries of `DuelMoves.Register{ id, name, icon, order, resolve }`; `resolve(context)` gets helpers
  (`context.Damage(power)`, `context.Boost(target, stat, stages)`, `context.Block()`, `context.Event(kind, fields)`,
  `context.Random()`) and never touches the state directly. `Duel.Moveset(duelist)` returns the move ids a duelist
  can use (for now the four base moves for every companion; the hook for movesets by creature type exists).
- R7: Base moves: `attack` (damage, power 40, 85-100% roll), `block` (the next hit on this duelist before its next
  turn deals 25%; not twice in a row), `guard` (defense +1 stage, max +3), `focus` (attack +1 stage, max +3). Stage
  factor `1 + 0.25 x stage` (+3 = 1.75x, -3 = 0.4x clamped).
- R8: Stalemate guard: after `Duel.TURN_LIMIT` (100) turns the side with the higher remaining health share wins
  (tie: draw).
- R9: Balance: with two equal 6-companion teams that only use `attack`, a duelist faints after 3 to 5 hits on
  average (simulation test over 200 seeds).
- R10: A Claude Code skill `.claude/skills/guildgames-new-move/SKILL.md` explains how to add a move, a new effect
  helper and a new event kind (files, locale, icon, tests, balance check, wire rules).

## Non-goals
- Learning or choosing moves per companion, type advantages, status conditions (poison, sleep), crits. The registry
  must allow them later without engine changes.
- Any network or UI code (091, 094).

## Design
- Files touched:
  - `Core/Minigames/Duel.lua` (new): state, turn order, `Apply`, faint/replace, win check, `Random`, `Moveset`,
    `Duelist(fighter)`, `TURN_LIMIT`, health formula `mhp = HEALTH_BASE + HEALTH_PER_VIT x vit` (constants tuned by T6).
  - `Core/Minigames/DuelMoves.lua` (new): the registry, the context helpers and the four base moves.
  - `GuildGames.toc`, `GuildGames-Dev.toc`: after `Arena.lua`, `DuelMoves.lua` before `Duel.lua` (Duel reads the registry).
  - `Locales/deDE.lua`: move names and tooltip texts ("-- duels" block).
  - `tests/test_duel.lua` (new), `tests/run.lua` (register).
  - `.claude/skills/guildgames-new-move/SKILL.md` (new, monorepo root).
- Data shape change: none (nothing stored; the state lives for one fight).
- Message shape change: none here (move ids become wire data in 091: they are a contract, never renamed).
- Pure logic lives in: `Duel`, `DuelMoves`; no client calls.

## Tasks
- [x] T1 (M): `Duel.Duelist`, `Duel.New(teamA, teamB, seed, inviter)`, turn order, `Duel.Random`. Verify: test_duel "new duel", "first turn by speed", "same seed same rolls".
- [x] T2 (M): `DuelMoves` registry + context helpers; the registry guard test (every entry: id pattern, name via `Text[...]`, icon path, resolve function, unique order). Verify: test_duel "move registry guard".
- [x] T3 (M): base moves attack/block/guard/focus with stage clamps and the block rule. Verify: test_duel "attack damage range", "block cuts the next hit", "block not twice", "stages clamp at 3".
- [x] T4 (M): `Duel.Apply` legality, faint, free replacement, forfeit, win, turn limit. Verify: test_duel "illegal actions", "faint needs a replacement", "last faint wins", "forfeit", "turn limit".
- [x] T5 (S): replay test: two engines fed the same action list end in the same state (state checksum `Duel.Checksum`, used by 091). Verify: test_duel "replay equal".
- [x] T6 (S): balance simulation (R9), tune `HEALTH_BASE`/`HEALTH_PER_VIT`/power. Verify: test_duel "hits to faint 3..5".
- [x] T7 (S): skill `guildgames-new-move` written against the finished code; dry run: add a throwaway move by following only the skill, tests pass, revert. Verify: log entry with the dry run.
- [x] T8 (S): locale keys (deDE). README and CHANGELOG lines moved to 094 (nothing is playable before the battle view).

## Review Focus (failure modes a happy-path test would miss)
1. RF1: block used, then the blocker switches out -> the block ends with the switch (no carried shield). Pinned by: T3
2. RF2: a move kills the last duelist of the mover's own side (future recoil) -> win check runs for both sides after every event list. Pinned by: T4
3. RF3: a stat of 1 vs 1e6 (`Arena.MAXIMUM_STAT`) -> damage stays an integer >= 1 and <= target health, no NaN/inf. Pinned by: T3
4. RF4: iteration order (`pairs`) never decides a result (both clients must agree). Pinned by: T5
5. RF5: a resolve function that errors -> `Apply` returns `nil, "move"` and the state is unchanged. Pinned by: T4

## Cross-cutting checklist
- [x] Protocol: unchanged here; 091 makes it 2.3 (additive).
- [x] Stored data: none; `Store.SCHEMA` stays 4.
- [x] Trust model: n/a here (pure engine); 091 validates peer actions through `Duel.Apply`.
- [x] Localization: only move ids in state and events; names via `Text`.
- [x] Load order: DuelMoves, Duel after Arena (Duel.Seed uses Arena.Seed); TOC and tests/run.lua PURE_FILES; test_load passes.
- [x] Packaging: new files under `Core/`, shipped by the existing `ship` globs; the skill is under `.claude/` (not shipped).
- [x] Tests: tests/test_duel.lua (17 tests) with RF1-RF5.
- [x] Docs: doc.md, skill guildgames-new-move; README/CHANGELOG with 094.

## Decisions (user answers and design choices, newest last)
- 2026-12-09: alternating turns ("your turn / his turn"), not simultaneous Pokemon-style picks (user wording; easier to show and to sync).
- 2026-12-09: duel stats come from the arena fighter snapshot (one stat source for arena and duels).
- 2026-12-09: no rewards, wagers, XP or need changes from duels in the first version (default; see open questions).
- 2026-12-09: user: a duel costs and pays nothing (no AzeCoin, XP, needs or hearts).
- 2026-12-09: health = 3.5 x vit; damage = attack x clamp(attack/defense with stages, 0.25..4) x power/40 x roll 85-100% (measured 4.27 hits per faint).
- 2026-12-09: stages reset and block ends when a duelist switches out; block ends at the blocker's next turn or after one hit.
- 2026-12-09: Defense Up / Attack Up refuse at +3 (`limit`), so the menu can grey them.

## Open questions
- none (answered 2026-12-09)
