# 060 Saved data per character: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> `281 passed, 1 failed` (the B008 test, added failing)
Result after work:    `luajit tests/run.lua` -> `290 passed, 0 failed`

Test file `tests/test_character_state.lua` is abbreviated `cs` below.

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | state belongs to the bound character | cs "the first character bound ... the next starts fresh"; test_wallet "every character of the account has its own wallet" | OFFLINE | `290 passed, 0 failed` | pass | 2026-11-29 |
| R2 | switching never moves gold or items (B008) | test_wallet "every character of the account has its own wallet; switching never moves gold" | OFFLINE | same | pass | 2026-11-29 |
| R3 | schema 3 -> 4, first bound character claims legacy | cs "the first character bound ..." | OFFLINE | same | pass | 2026-11-29 |
| R4 / RF1 | lines before the bind land in the bound character | cs "lines written before the bind land in the bound character" | OFFLINE | same | pass | 2026-11-29 |
| R5 / RF2 | completed name moves the state, nothing split | cs "a name completed after login moves the state" | OFFLINE | same | pass | 2026-11-29 |
| R6 / RF3 | prune keeps own characters' records | cs "own records survive a prune and /gg clean" | OFFLINE | same | pass | 2026-11-29 |
| R7 / RF4 | read-only: no migration, no writes | cs "read-only sessions migrate and bind nothing" | OFFLINE | same | pass | 2026-11-29 |
| R8 | sanitized at bind with its own name (B009) | cs "a state sanitized again under its own name keeps its open fights" | OFFLINE | same | pass | 2026-11-29 |
| R9 | pending marks per character | cs "what is keyed by another name stays with it"; test_survivor, test_lanerunner pending tests | OFFLINE | same | pass | 2026-11-29 |
| R10 | icon, notify, verbose stay account-wide | cs "the first character bound ..." (ui.caught, B sees A's notify) | OFFLINE | same | pass | 2026-11-29 |
| R11 | no stale db.me before the bind | cs "lines written before the bind ..." (`loaded.me == nil`) | OFFLINE | same | pass | 2026-11-29 |
| R12 | realm alias re-keys characters | `Store.CanonicalizeStoredNames` calls `RenameCharacter` (same code as R5) | READ-ONLY | Core/Data/Store.lua | - | 2026-11-29 |
| R13 | own records of another guild not shown | cs "own records survive a prune ... shown only in their guild" | OFFLINE | same | pass | 2026-11-29 |
| R14 | /gg clean keeps own records | cs same test | OFFLINE | same | pass | 2026-11-29 |
| RF5 | corrupt character entries | cs "garbage character entries are dropped on load" | OFFLINE | same | pass | 2026-11-29 |
| RF6 | legacy arena of another character not wiped | cs "what is keyed by another name stays with it" | OFFLINE | same | pass | 2026-11-29 |
| RF7 | failed 3 -> 4 migration keeps games | `KEEPS_GAMES[3]` in Store.Migrate; no test can make migration 3 fail | READ-ONLY | Core/Data/Store.lua | - | 2026-11-29 |
| R3 in game | dev build: schema 3 -> 4, the first login took the old state unchanged | user reloaded; SavedVariables GuildGames-Dev.lua (22:48) vs WoW's GuildGames-Dev.lua.bak (22:32, schema 3) compared field by field: ledger, 9 companions, 106 collection, 14 items, 25 open arena entries, gift, icon/notify settings, runner and lanes bests all the same; journal "the character's state was bound :: characters=1 claimedLegacy=true" | IN-GAME | SavedVariables on disk | pass | 2026-11-29 |
| T8 | second character fresh, back unchanged, /gg gift on it | user, in game: "works fine"; on disk up to 22:52 (second character 20.00g, first unchanged); the gift and the way back are not on disk yet | IN-GAME | user confirmation + GuildGames-Dev.lua 22:52 | pass | 2026-11-29 |

## In-game checklist (things only the user can do)
- [x] Install the build, log in on character A (the one played last): same state as before (dev build, 2026-11-29, from disk).
- [x] Log out, log in character B: 20g, empty inventory (dev build, 2026-11-29, from disk: balance 20.00g, no items, no companions, own journal `characters=2`).
- [ ] On B: `/gg gift` works once.
- [ ] Back to A: balance and items unchanged; rope icon and reminder settings the same on both.
- [ ] `/reload` on each: nothing changes. No Lua errors (`/console scriptErrors 1`).

## Accepted gaps
- RF7, R12 (READ-ONLY): accepted with the release request "works fine - commit push release" (user, 2026-11-29); no offline way to make migration 3 fail, the alias re-key reuses the tested rename.
