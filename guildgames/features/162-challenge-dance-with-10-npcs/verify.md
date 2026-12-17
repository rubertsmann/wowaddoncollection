# 162 Challenge dance with 10 NPCs: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 687 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 691 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | `/dance` (token DANCE) with no name after it while an NPC is targeted counts +1 | test_challenge_tracker "a plain /dance on an NPC counts once per NPC..." | OFFLINE | 691 passed, 0 failed | pass | 2026-12-16 |
| R2 | A player, a pet, no target, `/dance Name` or another emote counts nothing | same test (name, no NPC target, KISS, grouped); a pet target: Api.NpcID is nil for it, not run | OFFLINE | 691 passed, 0 failed | pass | 2026-12-16 |
| R3 | The danced set is per week, saved and sanitized like `kissed` (at most `MAXIMUM_TALKED`),  | test_challenges "danced NPCs survive a reload...", "the danced set is capped at the talked maximum" | OFFLINE | 691 passed, 0 failed | pass | 2026-12-16 |
| R4 | Reaching 10 pays 30 AzeCoin and a common spellbook once (paid mark) | test_challenges "dance counts each NPC once a week, apart from kisses; 10 pay 30 AzeCoin and a common book once" | OFFLINE | 691 passed, 0 failed | pass | 2026-12-16 |
| R5 | entry appended with a start week, pools valid, text fits | test_challenges "pools are valid", "an entry with a later start leaves earlier weeks untouched", "the same book for everyone..."; text width: in-game/simulator open | OFFLINE (width NOT-VERIFIED) | 691 passed, 0 failed | pass (width open) | 2026-12-16 |
| RF1 | the same NPC twice, with a /reload in between | test_challenges "danced NPCs survive a reload..." (SanitizePersisted on the saved state) | OFFLINE | 691 passed, 0 failed | pass | 2026-12-16 |
| RF2 | the emote menu sends DANCE through `C_ChatInfo.PerformEmote` while `DoEmote` is an alias | test_challenge_tracker dance test (performEmote + emote on one NPC = 1) | OFFLINE | 691 passed, 0 failed | pass | 2026-12-16 |
| RF3 | an old save without `danced` | test_challenges "danced NPCs survive a reload; an old week without them is repaired, kisses untouched" | OFFLINE | 691 passed, 0 failed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] `/ggd ch add dance10` (the entry is unscheduled), then target 2 NPCs, `/dance` at each, then once more at the first: the task shows 2/10. `/dance` with a player targeted: no change. On a German client also `/tanzen`.
- [ ] The task row: "Dance with 10 NPCs" / "Tanze mit 10 NPCs" and 2/10 fit without overlap.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
