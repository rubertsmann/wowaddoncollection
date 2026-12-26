# 196 Duel rounds by speed: spec

- Status: planned
- Created: 2026-12-26
- Target version: a later GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | changes 090 (alternating turns) and 091 (turn messages)

## Goal
Every round both players choose, then speed decides who acts first: the companion's speed times the speed of the move.

## Today (checked 2026-12-26)
- `Duel.New` compares the speed of the two first companions once: the faster side takes turn 1. After that the sides
  strictly alternate. A companion that comes in later never uses its speed, and moves have no speed.
- Bot fights, equal stats except speed, 1500 each: the faster side wins 58.9% (1v1) and 52.1% (3v3), the same at +1%
  and at +100% speed. So speed is worth the first turn and nothing else.

## Requirements
- R1 A round: both sides choose an action, hidden from each other, then both are carried out.
- R2 Order: switch, then item, then moves by `speed x move speed`; a tie by the seeded roll, equal on both clients.
- R3 Every move has a speed: quick, normal or slow, shown on its button and tooltip.
- R4 A companion that faints before its action loses it; its replacement comes in after the round.
- R5 The view shows when the opponent has chosen, never what, and who acts first and why.
- R6 Bots choose without seeing the other side's choice.
- R7 Durations and cooldowns count rounds; the moves are balanced again.

## Design
- `Duel.lua`: phase `choose` holding both actions, then `ResolveRound`; today's `Apply` steps become its parts.
- `DuelMoves` / `DuelAbilities`: field `speed` (quick 1.5, normal 1, slow 0.7: first values).
- `DuelSession`, `DuelRemote`: both seats are asked at once; a choice is sent when made, applied when both are there.
  Messages change, so the protocol minor goes up; duels already require equal versions.
- `DuelBot`, `DuelModel`, `DuelView`: simultaneous choice, waiting state, order display.

## Tasks
- [ ] T1 (L) engine rounds; T2 (M) move speeds for all moves; T3 (L) session and messages; T4 (M) bot
- [ ] T5 (M) view; T6 (M) balance; T7 (S) docs, DE, changelog

## Review Focus
1. RF1 Block, Purity and counters chosen by the slower side must still be worth a turn.
2. RF2 Stun and sleep landing before the target's action in the same round.
3. RF3 Both choices crossing on the network; pause, timeout and a lost message while only one side has chosen.
4. RF4 Both active companions faint in one round.

## Decisions
- 2026-12-09 (user, 090): alternating turns, not simultaneous picks. **Reversed** by the request below.
- 2026-12-26 (user): every round should be decided who attacks first, and an ability should have its own speed.

## Open questions
- Confirm the change to simultaneous hidden choices (needs: user)
- Should block and guard moves always act first in the round? Recommended: yes (needs: user)
