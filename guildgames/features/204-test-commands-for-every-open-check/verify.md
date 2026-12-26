# 204 Test commands for every open check: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.

Result after work: see the last log entry.

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | every open check has a command | test_load (coverage), `tools/test_commands.py --check` | OFFLINE | log | pass | 2026-12-26 |
| R2 | list, prepare, variants | test_load "every setup of every test command runs" | OFFLINE | log | pass | 2026-12-26 |
| R3 | tests, next, ok, fail | same test | OFFLINE | log | pass | 2026-12-26 |
| R4 | the list as a document | `--check` compares the generated files | OFFLINE | log | pass | 2026-12-26 |
| R5 | setups run without error or refusal | same test (timers run, refusals fail) | OFFLINE | log | pass | 2026-12-26 |
| R6 | needs are named | `docs/test-commands.md`, last column | READ-ONLY | read through | | 2026-12-26 |
| RF1 | new check without a command | test_load (coverage) | OFFLINE | log | pass | 2026-12-26 |
| RF2 | leftover duel | test_load, code | OFFLINE | log | pass | 2026-12-26 |

## In-game checklist (things only the user can do)
- [ ] 1. `/ggd tests` lists every feature with its command and count; `/ggd testshop` lists the Shop's checks.
- [ ] 2. `/ggd next`, look, `/ggd ok`; `/reload`, `/ggd tests`: the result is still there and `/ggd next` goes on.

## Accepted gaps
- none
