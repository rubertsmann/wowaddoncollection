# B001 Magic trap used up without a message

- Status: verifying
- Severity: S2
- Reported: 2026-11-28
- Found in: 0.15.x, reported while verifying feature 034
- Fixed in: -
- Links: [log](log.md)

## Report
- Who saw it: a guild member (told the user)
- Build / version: live 0.15.x
- Where: unknown
- What happened (their words, via the user): "a magic trap had been used without a message anywhere"
- Expected: a used trap prints "{item}: you caught {name}! (+{gold})" in chat; a refused trap keeps the item and shows the refusal (feature 034)
- How often: once reported

## Reproduction
- Steps: not reproduced yet
- Offline repro: none yet

## Hypotheses (not shown yet)
- H1: `guildgames/Core/Game/Catcher.lua` `Catcher.UseTrap`: `addon.Items.Use` consumes the trap, then
  `Catcher.PlayRopeEffect(unit)` runs **before** the chat line; an error in the effect (or in `ChatSafe` / `money`)
  leaves the trap gone and nothing printed.
- H2: the Inventory tab path (`UI/ShopView.lua`, trap branch / `usedElsewhere`) uses a trap without a target.

## Root cause
H1, shown offline: `Catcher.UseTrap` used the trap, then played the rope effect, and only then printed the message. An
error in the effect was swallowed by the event handler, so the trap was gone and nothing was printed. What broke the
effect in the reported case is not known. H2 is ruled out by reading: a trap without a target is refused and kept.

## Fix
- Change: `Core/Game/Catcher.lua` `Catcher.UseTrap`: the message comes right after the trap is used; the effect runs
  last, inside `Log.Protected` ("catcher.trapEffect"), so an error lands in the journal.
- Regression test: `tests/test_load.lua`, the trap part of the load test (the effect raises; the message is still printed)
- Protocol / schema: unchanged
- CHANGELOG: "Fixed: a used trap always says in the chat what it caught."

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | test_load, trap part | pass | 2026-12-26 |
| reported symptom gone | in game: use a trap on a normal enemy; chat line shown | NOT-VERIFIED | needs the user | | |

## Open questions
- How did they use the trap: target bag icon, Inventory tab, or target-frame mode? (needs: reporter)
- Their `/gg caught log 20 trap` output right after it happens (needs: reporter)

## Accepted gaps
- none yet
