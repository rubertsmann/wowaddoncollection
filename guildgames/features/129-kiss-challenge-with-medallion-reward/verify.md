# 129 Kiss challenge with medallion reward: verification

Levels: `OFFLINE` | `IN-GAME` | `MULTI-CLIENT` | `READ-ONLY` | `NOT-VERIFIED`.

Baseline before work: `luajit tests/run.lua` -> 668 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 681 passed, 0 failed (with 130)

| ID | Requirement / Review Focus | How verified | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | kiss metric, once per NPC/week, not grouped | test_challenges "each kissed NPC counts once a week..."; test_challenge_tracker "a plain /kiss on a targeted NPC..." | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |
| R1 | the real client calls DoEmote("KISS", "") for /kiss | in-game step 2 | NOT-VERIFIED | needs user | | |
| R2 | joins W51 from Wed 00:00 UTC, every later week, not ended weeks, retired stops it | "the kiss task joins the running week..." | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |
| R3 | 25 medallions once, no AzeCoin, daily limit not used, full stack partial | "...15 pay 25 Heart Medallions once..."; "the kiss reward fills the bags up..."; tracker "the reward line names the medallions" | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |
| R4 | 5th row, "25 x icon", card inside the stage | test_challenges_ui "from its start the kiss task is the fifth row..." | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |
| R4 | the row looks right (no overlap at 40 px rows) | in-game step 1 | NOT-VERIFIED | needs user | | |
| R5 | older peers skip kiss15 alone | "kissed NPCs survive a reload... a peer's kiss15 value is kept" (unknown id dropped alone); 1.12 runs the same SanitizeSection | READ-ONLY | Core/Data/Challenges.lua SanitizeSection | | |
| RF1 | no count for repeats, players, no target, a name, other emotes, grouped | tracker test | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |
| RF4 | frozen W51 gets it | "the kiss task joins..." | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |
| RF5 | layout bound | `LayoutBottom() <= STAGE_HEIGHT` | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |

## In-game checklist (things only the user can do)
Deployed 2026-12-15 09:20; a **game restart** is needed (new file in the TOC from 130).
The task only shows from 2026-12-16 00:00 UTC (01:00 German time). To check it today in the dev build, nothing in the
code moves the start; test it tomorrow, or tell me to add a dev command that sets the start to now.
- [ ] 1. Challenges panel: 5 rows, the 5th "Kiss 15 NPCs" with "0 / 15" and "25 x" + medallion icon on the right; the
      active card below is fully visible; nothing overlaps.
- [ ] 2. Target a friendly NPC, type `/kiss`: the row shows 1 / 15. Kiss the same NPC again: still 1. `/kiss` with no
      target, or on a player: no count. `/gg caught log 5 kiss` shows `caught.challenge.kiss npc=...`.
- [ ] 3. At 15: completion banner, chat "You got 25 Heart Medallion.", Inventory > Care shows 25 more.

## Accepted gaps
- none
