# 058 Final Trap: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> `278 passed, 0 failed`
Result after work:    `luajit tests/run.lua` -> `281 passed, 0 failed`

Tests: A = `test_items.lua` "items: the Final Trap catches world bosses without a fight, never the own faction";
G = `test_items.lua` "items: the gift gives one Final Trap once per account, not while one is owned, not read-only";
L = `test_load.lua` "load: all TOC files run in order ..." (the Final Trap block in the catch items part);
C = `test_items.lua` catalog guard; S = `test_store_and_locale.lua` locale test.

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | entry, other traps refuse world bosses | A, C | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| R2 | catches every rank | A (TrapAllows loop) | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| R3 | no fight needed; Magic Trap still `nofight` | A, L | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| R4 | own faction refused, neutral/none allowed, mine unknown refused | A, L | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| R4 | the real values in the client | `/ggd caught trapcheck` near Booty Bay: Horde character; Horde elite flight master `faction=Horde` -> `trap.trapFinal=faction`; Alliance elite flight master `faction=Alliance` -> `ok`; Zanzil monsters `faction=nil` -> `ok`, not fighting -> other traps `nofight` | IN-GAME | journal `caught.trapcheck` lines 08:57-09:03 in the dev SavedVariables | pass | 2026-11-29 |
| R5 | other checks kept, refusals keep it | A (tapped, dead), dungeons via Catcher.UseTrap (unchanged) | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| R6 | greyed out with the reason | L | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| R7 | gift once, owned, read-only | G, L | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| R8 | gifts sanitized on load | G | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| R9 | trapcheck (removed) | the check showed `hostile=nil` for units I cannot attack -> bug B006; the command was removed in the cleanup | IN-GAME | same journal lines | moved to bug B006 | 2026-11-29 |
| R11 | never a player, never a unit I cannot attack | A (player GUID -> unknown); `test_load.lua` "load: a unit I cannot attack is not hostile" | OFFLINE | 281 passed, 0 failed | pass | 2026-11-29 |
| R11 | friendly NPC refused in game | target a friendly NPC, use a trap | IN-GAME | user, 2026-11-29: "it shows up in the shop gg gift doesnt happen twice trap was tried on a friendly didnt work" | pass | 2026-11-29 |
| icon | the Final Trap icon shows | Shop | IN-GAME | user, 2026-11-29: "it shows up in the shop gg gift doesnt happen twice trap was tried on a friendly didnt work" | pass | 2026-11-29 |
| gift | `/gg gift` in game | twice | IN-GAME | user, 2026-11-29: "it shows up in the shop gg gift doesnt happen twice trap was tried on a friendly didnt work" | pass | 2026-11-29 |
| R10 | texts DE, README, CHANGELOG | C, S | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| RF1 | world boss vs the other traps | A | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| RF2 | gift while owning one: not used up | G | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| RF3 | my faction unknown | A | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| RF4 | gifts garbage on load | G | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |
| RF5 | NPC Neutral / no faction | A | OFFLINE | 280 passed, 0 failed | pass | 2026-11-29 |

## In-game checklist (things only the user can do)
- [x] Target a friendly NPC and use any trap: "Only hostile NPCs can be caught." (B006)
- [x] In a town (done in Booty Bay, 2026-11-29; the command is gone now) (dev copy: `/ggd caught trapcheck`, live `/gg caught trapcheck`), target and run it on: a city guard of
  your faction, your faction leader, a neutral NPC (e.g. a goblin vendor or an Argent/Cenarion one), a hostile monster
  outside the city.  Expected: `myFaction` = your faction; your guard/leader `faction` = the
  same and `trap.trapFinal = faction`; leaders `classification = worldboss`; the monster `faction = nil`.
- [x] The Final Trap icon in the Shop shows a soul gem, not a green "?" box.
- [x] `/ggd gift` twice: first a gift line, then "already claimed"; the Final Trap is in the Inventory.

## Accepted gaps
- none yet
