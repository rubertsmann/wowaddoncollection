# 086 Endtrap (catch in dungeons): verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> `376 passed, 1 failed` (the failure came from the B017 work already in the tree; gone on rerun)
Result after T1:      `luajit tests/run.lua` -> `378 passed, 0 failed`

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | probe never raises, no range call in combat | "load: the dungeon probe survives secret, missing and raising reads"; `/ggd caught dungeonprobe` in the dev command smoke | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| R1 | probe output in a real dungeon | T2 data run: trash (un-pulled, combat, dead) and a boss, Ragefire Chasm | IN-GAME | dev journal `caught.dungeon.probe` 23:20-23:24, `evidence/probe.md` | pass | 2026-12-08 |
| R2 | catalog entry | test_items "the Endtrap catches in dungeons ..." (entry) + catalog guard | OFFLINE | 400 passed, 0 failed | pass | 2026-12-08 |
| R3 | Endtrap catches in instances, others refused | test_items (TrapRefusal "instance"); test_load dungeon block (UseTrap trapFinal refused, trapEnd caught) | OFFLINE | 400 passed, 0 failed | pass | 2026-12-08 |
| R4 | hidden values allow, readable ones refuse | test_items (tapped, dead, own faction unknown refuse; all hidden catches) | OFFLINE | 400 passed, 0 failed | pass | 2026-12-08 |
| R5 | hidden GUID / not a creature refused, trap kept | test_load dungeon block (hides); test_items (Pet- GUID "unknown") | OFFLINE | 400 passed, 0 failed | pass | 2026-12-08 |
| R6 | range rule | test_items ("range", dungeon only); test_load (out of range refused, kept) | OFFLINE | 400 passed, 0 failed | pass | 2026-12-08 |
| R7 | hidden classification -> worldboss | test_items (collection cls worldboss / elite readable); test_load | OFFLINE | 400 passed, 0 failed | pass | 2026-12-08 |
| R2-R8 | in a real dungeon | T6 | NOT-VERIFIED | needs the user | | |
| R8 | row shows the Endtrap, greys others | code: CatchItems.Refusal passes instance | READ-ONLY | needs T6 | | |
| R9 | texts, README, CHANGELOG | locale test, catalog guard | OFFLINE | 400 passed, 0 failed | pass | 2026-12-08 |
| RF1 | secret never compared/printed | probe test with a secret that raises on compare/index/tostring/concat | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| RF2 | other traps refused in a dungeon, also in the row | test_items + test_load | OFFLINE | 400 passed, 0 failed | pass | 2026-12-08 |
| RF3 | hidden classification is a decision | Decisions + test_items | OFFLINE | 400 passed, 0 failed | pass | 2026-12-08 |
| RF4 | friendly NPC / pet | test_items (Pet- GUID); `hostile == false` refuses in UseTrap | OFFLINE | 400 passed, 0 failed | pass | 2026-12-08 |
| RF5 | older build drops trapEnd | `Items.SanitizePersisted` drops ids not in the catalog (same code in 1.4.0) | READ-ONLY | Core/Minigames/Items.lua SanitizePersisted | | |

## In-game checklist (things only the user can do)
- [ ] T2 data run: `/reload` (dev build deployed 2026-12-08), enter any dungeon. Target an enemy that is not pulled yet and run
  `/ggd caught dungeonprobe`. Then the same on an enemy in combat (no blocked-addon dialog expected), then on a boss
  (in or out of combat). Expected: one chat block per run; the journal keeps it (`/gg caught log 10 probe`).
- [ ] T6 (dev copy, game restart not needed, `/reload`; get one Endtrap with `/ggd caught setup items` or buy it):
  1. Dungeon, out of combat, an un-pulled trash mob within ~28 yd: the catch-items row shows the Endtrap in colour and
     the Magic/Final Trap greyed out ("Only the Endtrap catches ..."). Click the Endtrap: "Endtrap: you caught ...".
  2. Out of combat, a mob far away (~40 yd): "Too far away" and the trap is kept.
  3. In combat on a boss: the Endtrap catches (no range check in combat), no blocked-addon dialog.
  4. The companion shows its model; `/gg caught log 5 trap` has the catch.
  5. The rope icon / a throw in the dungeon says "Only the Endtrap catches in dungeons and raids.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:

Shelved 2026-12-08 (user): the Endtrap rows (R2-R9, RF2-RF5, T6) no longer apply; the Endtrap code was removed. T6 step 1
failed in game (every use refused "hidden"), which led to the shelving.
