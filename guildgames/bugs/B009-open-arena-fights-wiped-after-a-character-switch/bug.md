# B009 Open arena fights wiped after a character switch

- Status: verifying
- Severity: S1
- Reported: 2026-11-29
- Found in: 0.18.1 (code scan for feature 060, not seen in game)
- Fixed in: 0.19.0
- Links: [log](log.md) | fix planned in [060](../../features/060-saved-data-per-character/spec.md)

## Report
- Who saw it: nobody yet; found by reading the code
- Build / version: 0.18.1
- Where: arena, two characters on one account
- What happened: n/a (code finding)
- Expected: open challenges, answers, bets and counter offers, and their paid wagers, survive a /reload
- How often: whenever the state holds an entry of a different character than the one passed as owner

## Reproduction
- Steps (from the code): char A sends an arena challenge (wager paid). Log out, log in char B, `/reload` on B.
  The load sanitizes `db.caught.arena` with `db.me` = B; A's challenge fails the owner check and the whole section is
  replaced by empty tables.
- Offline repro: none yet

## Hypotheses (not shown yet)
- none: see Root cause (shown in code, not yet by a test)

## Root cause
`Core/Minigames/AzeCaught.lua:1974` passes `savedVariables.me` (the last session's character, account-wide) as the arena
owner; `Core/Minigames/Arena.lua:594` refuses an own-side entry of another name, `each` fails the whole section
(`Arena.lua:585`), and the repair at `Arena.lua:1172` empties `ch`, `an`, `bt`, `co`.

## Fix
- Change: feature 060 gives each character its own arena state, sanitized with that character's name.
- Regression test: in 060 T2
- Protocol / schema: schema 4 (060)
- CHANGELOG: -

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | | | |
| reported symptom gone | in-game | NOT-VERIFIED | | | |

## Open questions
- Has a player lost an open fight this way? (needs: user)

## Accepted gaps
- none yet
