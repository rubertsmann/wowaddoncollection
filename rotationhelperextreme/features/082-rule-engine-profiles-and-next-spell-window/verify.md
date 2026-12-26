# 082 Rule engine, profiles and next-spell window: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 18 passed, 0 failed (081)
Result after work:    `luajit tests/run.lua` -> 50 passed, 0 failed (with 085)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | priority list, big + next icons | "rules: first passing rule wins, queue holds each spell once"; user in game: "the ui reacts accordingly and also displays the correct buttons when the buff runs out" | IN-GAME | user report; 50 passed | pass | 2026-12-06 |
| R2 | rules by drop, toggle, move, conditions | "store: rules add, move, remove", "store: conditions add, remove, kind change keeps fields sane"; user built profiles in game | IN-GAME | SavedVariables `RotationHelperExtreme-Dev.lua` (read 2026-12-06 22:20): 5 profiles, 0/5/11/11/11 rules | pass | 2026-12-06 |
| R3 | condition kinds, negate, any spell | "rules: buff missing, threshold, negate, ...", "rules: totem, combat, target and another spell's cooldown" | OFFLINE | 50 passed, 0 failed | pass | 2026-12-06 |
| R4 | hidden auras: pre-combat read, own casts, learned duration | "tracker: ..." (5 tests); in game the window followed a buff running out | IN-GAME | user report; SavedVariables `RotationHelperExtreme-Dev.lua` (read 2026-12-06 22:20): learned durations 600 / 600 / 25 s | pass | 2026-12-06 |
| R5 | window: big icon, key, small icons, move, lock | user used the window in fights | IN-GAME | user report; `display.shown = true` | pass (key text not separately confirmed) | 2026-12-06 |
| R6 | profiles create/copy/rename/delete/switch, per character | "store: profile create, copy, rename, delete; never without a profile"; template profile created in game | IN-GAME | SavedVariables `RotationHelperExtreme-Dev.lua` (read 2026-12-06 22:20): "Shaman healing1" active in the fights | pass | 2026-12-06 |
| R7 | shaman preset once | "store: new database, shaman preset ...", "store: migration ... the preset comes back only once" | OFFLINE | 50 passed | pass | 2026-12-06 |
| R8 | validation panel: results, checks, sources, history | simulator shots (live view, fights view, copy) | NOT-VERIFIED (in game) | sim shots only | pending: user opens `/shhd check` in a fight | 2026-12-06 |
| R9 | nothing raises in combat | api tests (secret / missing / raising); simulator | OFFLINE | 50 passed; sim 0 Lua errors (5 fights recorded in game; no error check was asked for) | pass offline | 2026-12-06 |
| R10 | ALL / ANY | "rules: any-of conditions (this or that), the own spell stays required" | OFFLINE | 50 passed | pass | 2026-12-06 |
| R11 | spell catalogue | "catalog: scan an id range in slices, search by name or id"; simulator scan | OFFLINE | 50 passed; sim shot | pass offline; not run in game | 2026-12-06 |
| R12 | fight recording, scoring, last 5 kept | "journal: casts scored against the recommendation, ..." | IN-GAME | SavedVariables `RotationHelperExtreme-Dev.lua` (read 2026-12-06 22:20): fights = 5 (kept limit), casts/matched 2/2, 3/3, 0/0, 5/3, 7/3 | pass | 2026-12-06 |
| RF1 | hidden value is unknown, never false | "tracker: hidden from the start is unknown, not missing" | OFFLINE | 50 passed | pass | 2026-12-06 |

## In-game checklist (things only the user can do)
- [x] Build rules, fight with the window (user, 2026-12-06).
- [ ] `/console scriptErrors 1`, a fight with `/shhd check` open: every rule shows a state, checks show sources
  `live` before and `timer` / `pre-combat` / `guess` during the fight, no Lua error.
- [ ] `/shhd find`: scan, search a spell, pick it for a rule.

## Accepted gaps
- none yet
