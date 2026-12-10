# 102 Creature library collection from the guild: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 518 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 524 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | maintainer-only button, tooltip summary | test_load (window builds); in-game step 1 | OFFLINE / IN-GAME | 524 passed; user QA 2026-12-10 ("button worked") | pass | 2026-12-10 |
| R2 | request rules (maintainer only, fresh, cooldowns) | test_creature_collect "only the maintainer asks ..." | OFFLINE | 524 passed | pass | 2026-12-10 |
| R3 | answer: news only, parts, empty part, size | test_creature_collect "an answer carries only news ..." | OFFLINE | 524 passed | pass | 2026-12-10 |
| R4 | receive: checked, newest ask, once per part, member counts | test_creature_collect "the maintainer keeps ...", "stored collection is checked on load ..." | OFFLINE | 524 passed | pass | 2026-12-10 |
| R5 | generator merges collected | test_creature_collect "the generator merges ..." | OFFLINE | 524 passed | pass | 2026-12-10 |
| R6 | chat line, option off | test_creature_collect ("off"); in-game step 3 | OFFLINE / IN-GAME (option) | 524 passed; user QA 2026-12-10 | pass (chat line: with the guild) | 2026-12-10 |
| RF1 | request from anyone else: no answer | "only the maintainer asks ..." ("viewer") | OFFLINE | 524 passed | pass | 2026-12-10 |
| RF2 | garbage or huge answer: dropped field by field, capped | "the maintainer keeps ..." (bad entries, too many, escape codes) | OFFLINE | 524 passed | pass | 2026-12-10 |
| RF3 | many members at once: paced | random 0-20 s pause, parts <= 40 chunks ("an answer carries only news ...") | OFFLINE (size) / MULTI-CLIENT needed | 524 passed | open: needs the guild | 2026-12-10 |

## In-game checklist (things only the user can do)
Restart the game first (new files in the TOC). The dev build only reaches other dev clients: steps 1-3 work alone,
the guild collection needs the live build with this version on several members (after a release).
- [x] 1. Maintainer character, GuildGames window: a beast icon bottom left, right of the (i) builds button, not overlapping it; tooltip "Creature library", shipped version 1 with 200 creatures, "Not asked yet."
- [x] 2. Click it: chat "Asked the guild ..."; clicking again at once: "Asked a moment ago: wait a minute."; the tooltip shows "Last asked ...: 0 members answered".
- [x] 3. Options > Companion duels: "Share creature knowledge: on" with its tooltip; it toggles.
- [ ] 4. (After a release, live build) ask with members online: each says "Sent N creatures to ..." in chat; the tooltip counts members; after a /reload or logout, `creatures.collected` is in GuildGames.lua and `luajit tools/creature_library.lua ...` reports "N collected from the guild".

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
