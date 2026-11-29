# B005 Trap can catch the same NPC again after a minute

- Status: fixed
- Severity: S3
- Reported: 2026-11-29
- Found in: 0.17.0 (code review of the traps, not seen in play)
- Fixed in: 0.18.0
- Links: [log](log.md)

## Report
- Who saw it: Claude, reviewing the trap code with the user
- Build / version: 0.17.0
- Where: AZEcaught catch items (Magic Trap, Elite Magic Trap, Rare Magic Trap), open world, in combat
- What happened: `AzeCaught.TrapCatch` only refused NPCs in `AzeCaught.rolled`, which `ExpireThrows` forgets after
  60 s. A trapped NPC stays alive and fighting, so a second trap on it a minute later caught it again (second catch,
  second reward). The user agreed with the fix: "sounds reasonable".
- Expected: an NPC is caught at most once (README: a trapped NPC counts as rolled; rope throws also refuse for 10 min
  through `AzeCaught.thrown`).
- How often: always in the core; unreachable in play because the only caller (`UI/CatchItems.lua`) hides the button
  for an NPC that `AzeCaught.Tried` reports.

## Reproduction
- Steps: trap an NPC, wait more than 60 s while it keeps fighting, call the trap on it again from the core.
- Offline repro: `tests/test_items.lua` "items: traps catch at any health by tier, never world bosses; a refusal keeps the trap"

## Root cause
`Core/Minigames/AzeCaught.lua` `TrapCatch`: the only repeat check was `AzeCaught.rolled[guid]`, whose mark expires after
60 s (`ExpireThrows`); the 10-minute `thrown` mark that `TrapCatch` itself sets was never read.

## Fix
- Change: `TrapCatch` refuses with `rolled` when `AzeCaught.Tried(guid)` is true (rolled, or thrown without an armed
  rope). An armed rope can still be replaced by a trap; a Second Chance NPC (thrown cleared) can still be trapped.
- Regression test: the test above, extended: expire the marks after 61 s, trap again -> "rolled", trap kept.
  FAIL before, pass after.
- Protocol / schema: unchanged
- CHANGELOG: "Fixed: a Magic Trap can no longer catch the same enemy a second time a minute after the first catch (B005)."

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | `278 passed, 0 failed` | pass | 2026-11-29 |
| reported symptom gone | not reachable in play (UI already hid the button) | NOT-VERIFIED | no in-game symptom existed | accepted | 2026-11-29 |

## Open questions
- none

## Accepted gaps
- in-game check: not needed, the symptom was never reachable in play (the user agreed with the fix: "sounds reasonable")
