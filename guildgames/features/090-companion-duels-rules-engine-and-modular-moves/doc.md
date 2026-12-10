# 090 Companion duels: rules engine and modular moves: documentation

Status: offline-verified engine, not playable on its own (the invite, team pick and battle view are 091-094).

## What it does
Runs a turn-based fight of two teams of 1..6 companions. Both clients of a duel feed the same actions into
`Duel.Apply` and get the same state and events; nothing is stored or paid (user decision: duels cost and pay nothing).

## Rules
| Rule | Value |
|---|---|
| Stats | the arena fighter snapshot (`Arena.Fighter`: atk, def, spd, vit, level, training, buffs) |
| Health | 3.5 x vit |
| First turn | the faster first duelist; a tie: the inviter (side a) |
| Turns | alternate; one action each: move, switch, item (095), forfeit (any time) |
| Damage | attack x clamp(attack x stage / defense x stage, 0.25..4) x power/40 x roll 85-100%, at least 1 |
| Stages | attack/defense -3..+3, factor 1 + 0.25 x stage (at least 0.4); reset on switch |
| Faint | the owner picks a replacement, free; no duelist left: the other side wins (both at once: draw) |
| Turn limit | 100 turns: the higher remaining health share wins |

## Base moves
| Id | Name | Effect |
|---|---|---|
| `attack` | Attack | power 40 hit |
| `block` | Block | the next hit before the user's next turn deals 25%; not twice in a row |
| `guard` | Defense Up | defense +1 stage (refused at +3) |
| `focus` | Attack Up | attack +1 stage (refused at +3) |

## How it works
- `Core/Minigames/DuelMoves.lua`: `Register`, `RegisterItemEffect`, `MovesetFor` (`TYPE_MOVESETS` hook), `Context`
  (helpers and the event each produces), `DamageAmount`, `StageFactor`.
- `Core/Minigames/Duel.lua`: `New(teamA, teamB, fightID)`, `Refusal`, `Apply` (returns a new state; the old one is
  never changed), `Random(seed, turn)`, `Checksum` (091 sends it with each action), `Active`.
- Events for the battle view: `move`, `hit`, `boost`, `block`, `heal`, `revive`, `item`, `switch`, `faint`, `win`.
- Adding a move: skill `guildgames-new-move`.

## Limits
- No type advantages, status effects or crits yet (the registry allows them).
- Move ids are wire data from 091 on: never renamed or reused.

## Verification
[verify.md](verify.md): every requirement OFFLINE (tests/test_duel.lua). Open: the move icons in game (with 094).
