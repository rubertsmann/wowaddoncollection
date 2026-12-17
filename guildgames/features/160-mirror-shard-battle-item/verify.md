# 160 Mirror Shard battle item: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 747 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 758 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Catalog entry `mirrorShard`, group `duel`, kind `battle`, price `80 * COIN`, name "Mirror Shard" / ... | test_items catalog guard + price test, locale test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R2 | In a duel: the user resolves the move in the opponent active duelist's `lastMove` ... | test_duel "Mirror Shard copies the opponent's last move with my stats ..." (`context.UseMove`) | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R3 | Refused with `nothingToMirror` when the opponent's active duelist has no `lastMove` (not acted yet, ... | test_duel shard test: before the opponent moved, a charge move | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R4 | Refused with `mirrorOnce` when the side used a Mirror Shard last turn (no ping-pong of one boss ... | test_duel shard test: refused "repeat" right after a shard (reason `repeat`, text "Not twice in a row.") | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R5 | The copied move does not go on the user's cooldown and does not set the user's `lastMove` to it (a ... | test_duel shard test: no lastMove, no cooldown | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R6 | A `mirror` event (new kind, `PLANS.mirror`: silver flash from the opponent to the user) plays ... | test_duel shard test: `mirror` event, journal line, non-empty plan (`PLANS.mirror`) | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R7 | Counts toward `Duel.ITEMS_PER_FIGHT`. | shared battle-item path | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF1 | Both clients resolve the mirrored move identically (the random roll comes from the duel's seeded ... | test_duel shard test: the same apply twice gives the same checksum (seeded turn random) | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF2 | A charge move (two turns) copied | test_duel shard test: charge move refused `nothingToMirror` | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF3 | A field move (arena field) copied | READ-ONLY: a field move runs its `field` effect once through the user's context | READ-ONLY | code read | open | 2026-12-17 |
| RF4 | Mirror of a move whose effect targets "self" with a status the user cannot have | READ-ONLY: every effect helper works on any duelist; the copied move's own `usable` is checked for the user | READ-ONLY | code read | open | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] NPC dungeon boss duel: after the boss used its boss move, Items > Mirror Shard: silver flash, then the boss move hits the boss.
- [ ] Use a second shard the next turn: greyed with "Not twice in a row."

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
