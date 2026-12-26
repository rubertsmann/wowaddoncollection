# 149 Ten more weekly challenges: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 686 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 687 passed, 0 failed (T1, T7 code)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | `from` on WEEKLY/ACTIVE leaves earlier weeks unchanged | test_challenges "an entry with a later start leaves earlier weeks untouched" | OFFLINE | 687 passed, 0 failed | pass | 2026-12-16 |
| R2 | UNSCHEDULED entries change no week | same test, weeks W48-2028 compared before/after | OFFLINE | 687 passed, 0 failed | pass | 2026-12-16 |
| R3 | probes P1-P5 answered before 167/168/169/171/172 | `/ggd chprobe` in game, docs/api-findings.md | NOT-VERIFIED | | | |
| R4a | one start for all entries, every entry gets its week, rows fit EN/DE | test_challenges "the second set starts together on one Monday, and every entry gets its week"; evidence/new-rows-*.webp (simulator) | OFFLINE | 995 passed, 0 failed | pass | 2026-12-26 |
| R4b | release: the start Monday, pinned week sets, CHANGELOG | test_challenges rotation, CHANGELOG | NOT-VERIFIED | needs the release Monday from the user | | |
| RF1 | merged feature released early changes nothing | T1 test | OFFLINE | 687 passed, 0 failed | pass | 2026-12-16 |
| RF2 | mixed versions in the release week | CHANGELOG note | NOT-VERIFIED | | | |
| RF3 | probe-dependent feature built before its probe | spec "Depends on" | NOT-VERIFIED | | | |

## In-game checklist (things only the user can do)
- [ ] `/ggd ch probe on` run (lines also land in `db.challengeProbe` after a logout/reload): fish once, loot a corpse, fight to low health, die once, jump in place and running, kill a level 1 critter and a level 1 enemy

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
