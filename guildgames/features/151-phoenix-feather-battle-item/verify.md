# 151 Phoenix Feather battle item: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 747 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 758 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Catalog entry `phoenixFeather`, group `duel`, kind `battle`, `wound = "revive"`, price `90 * COIN`, ... | test_items catalog guard + price test, locale test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R2 | In a duel: `target = "fainted"`, the view opens the round-portrait pick of fainted team slots; ... | test_duel "Phoenix Feather revives ... 60%"; the portrait pick is the generic `target = "fainted"` path of the view (Smelling Salts) | OFFLINE | 758 passed, 0 failed; pick UI in game NOT-VERIFIED | pass | 2026-12-17 |
| R3 | Outside a duel: gets a fainted companion up at 60% from Abilities > Items; refused when the ... | test_more_items "Phoenix Feather gets a fainted companion up at 60%" | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R4 | Shows in the Abilities Items tab with its count, next to Smelling Salts. | test_healing_items / test_load Items tab id lists (phoenixFeather after smellingSalts) | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R5 | Counts toward `Duel.ITEMS_PER_FIGHT`; leaves the inventory only when the duel applied the action. | shared battle-item path: test_duel "three battle items per side" (limit), inventory removal on the duel use | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF1 | A forged action naming a non-fainted slot (other client) | test_duel phoenix test: slot 3 (standing) refused "slot" | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF2 | Feather used on the active fainted duelist (forced switch pending) | READ-ONLY: a fainted active duelist puts the duel in the replace phase, where only `replace` is allowed (Duel.Refusal), same as Smelling Salts | READ-ONLY | code read | open | 2026-12-17 |
| RF3 | Built before 150: the share field must exist; order 150 | 150 built first; `share` on the effect entry, read by Items.EFFECTS.battle | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] Duel with a fainted companion: Items > Phoenix Feather opens the portrait pick, pick the fainted one: it gets up at 60%.
- [ ] Fainted companion outside a duel: Abilities > Items, click: the ring shows 60%.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
