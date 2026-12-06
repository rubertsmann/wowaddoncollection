# 079 Tolerant record checks: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 547 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 565 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | unknown well-formed value -> entry skipped, record kept | `tests/test_forward_compat.lua`: access / offers / discovery / feedback / RF6 / reputation-cooldowns tests | OFFLINE | unknown entries absent, rest kept, skipped counts | pass | 2026-12-06 |
| R2 | over-limit -> cut at the limit, same entries on every client | `test_forward_compat`: RF2 access, offers, discovery, character; feedback newest kept | OFFLINE | both insertion orders give the same key set; orders: claims deliberately not cut (DEVIATION, log 20:16) | pass | 2026-12-06 |
| R3 | unknown order `closed` value kept, counts as `done` | `test_forward_compat`: "an unknown closed value counts as done" | OFFLINE | closed = done, closedAt/closedBy kept | pass | 2026-12-06 |
| R4 | malformed data still rejected | `test_forward_compat` RF4 + malformed cases per module; `test_hardening`, `test_access`, `test_offers`, `test_feedback` | OFFLINE | all malformed cases return nil | pass | 2026-12-06 |
| R5 | persisted data uses the same tolerant rules | `test_forward_compat` "(R5): persisted records keep their known part"; `test_load` green | OFFLINE | SanitizePersisted drops 0, known part kept | pass | 2026-12-06 |
| R6 | nothing sent changes (protocol 3.2, schema 9) | full suite (wire tests unchanged) + diff review: only sanitizers, Sync wrapper, Model history changed | OFFLINE | 565 passed; `review/tolerant-record-checks.md` | pass | 2026-12-06 |
| R7 | skipped entries noted in the trace | `test_forward_compat` "(R7) ... one trace note with the count" | OFFLINE | one sys note with "2 skipped"; none without skips | pass | 2026-12-06 |
| RF1 | 100 000 unknown entries -> stops at the ceiling | `test_forward_compat` "(RF1) 100 000 unknown entries"; claims 100 000 case; review timing run | OFFLINE | <= 100 reads for limit 10; char 200x30 000 in 0.01 s | pass | 2026-12-06 |
| RF2 | two clients cut the same record identically | `test_forward_compat` RF2 tests | OFFLINE | identical key sets from both insertion orders | pass | 2026-12-06 |
| RF3 | unknown `closed` merge converges in both arrival orders | `test_forward_compat` "(RF3) unknown closed merges ..." | OFFLINE | same closed/closedAt/closedBy and version in both orders | pass | 2026-12-06 |
| RF4 | malformed value in a tolerant spot still rejected | `test_forward_compat` "(RF4) access still rejects malformed data" + per-module malformed asserts | OFFLINE | nil for `bag|x`, non-boolean att, bad counts | pass | 2026-12-06 |
| RF5 | a shortened copy is never re-served to others | read `LibGuildSync/Sync.lua:465-474` `_onRequest` | READ-ONLY | answers only with `kind.myRecord` (own record) | reasoned | 2026-12-06 |
| RF6 | skipped unknown claim does not cause an OPUSH loop | `test_forward_compat` "(RF6) an unknown claim state is kept inert" | OFFLINE | version includes the inert claim t; second merge returns false | pass | 2026-12-06 |

## In-game checklist (things only the user can do)
- [ ] Two clients (this build + 2.5.3) in the guild: `/ps comm` shows both, records sync both ways, no Lua error.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
