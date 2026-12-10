# 095 Companion duels: battle items: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 470 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 478 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | see spec.md | test_duel "every battle item has a duel effect and every item effect a battle item"; test_items catalog guard + "a battle item is only used by a duel" | OFFLINE | 478 passed, 0 failed | pass | 2026-12-10 |
| R2 | see spec.md | test_duel "Healing Draught heals 35% ..., refused at full health", "Smelling Salts revive a fainted bench member at 25% ..."; test_items prices | IN-GAME | 478 passed, 0 failed + GuildGames-Dev.lua 11:54:16 `[caught.item.use] item=healingDraught left=2` and `[caught.duel] ... setzt Heiltrank ein.`; user QA "worked as expected" | pass | 2026-12-10 |
| R3 | see spec.md | test_load "the duel Items menu ...": refused (full health) keeps the item and the turn; applied takes it and uses the turn | IN-GAME | 478 passed, 0 failed + GuildGames-Dev.lua 11:54:16 `[caught.item.use] item=healingDraught left=2` and `[caught.duel] ... setzt Heiltrank ein.`; user QA "worked as expected" | pass | 2026-12-10 |
| R4 | see spec.md | test_duel "three battle items per side and fight"; test_duel_remote "a peer's fourth battle item ends the duel as desync, not applied" | OFFLINE | 478 passed, 0 failed | pass | 2026-12-10 |
| R5 | see spec.md | test_load "the duel Items menu ...": none owned -> greyed "No battle items"; only battle items listed with counts | IN-GAME | 478 passed, 0 failed + GuildGames-Dev.lua 11:54:16 `[caught.item.use] item=healingDraught left=2` and `[caught.duel] ... setzt Heiltrank ein.`; user QA "worked as expected" | pass | 2026-12-10 |
| R6 | see spec.md | read: `.claude/skills/guildgames-new-item/SKILL.md` section 3 + AzeCoin economy; `guildgames-new-move` links it | READ-ONLY | skill files | pass | 2026-12-10 |
| R7 | see spec.md | test_load overlap test (0-9 items, 1-6 targets); test_duel_view_model "battle items play their icon ..."; looks: user QA run | IN-GAME | 478 passed, 0 failed; user: "worked as expected reloaded" (2026-12-10 11:56) | pass | 2026-12-10 |
| RF1 | see spec.md | test_load (full health refused: kept); a desync after the `act` went out keeps it used (consumed in the same call that sends) | OFFLINE | 478 passed, 0 failed (desync case: READ-ONLY, by code) | pass | 2026-12-10 |
| RF2 | see spec.md | test_duel "Smelling Salts ...": none fainted -> `fainted`, turn and count unchanged | OFFLINE | 478 passed, 0 failed | pass | 2026-12-10 |
| RF3 | see spec.md | test_duel_remote "a peer's fourth battle item ..." | OFFLINE | 478 passed, 0 failed | pass | 2026-12-10 |

## In-game checklist (things only the user can do)
- [x] V1 `/reload`, `/ggd caught setup items` (3 of every item): the Shop and Inventory show the group "Duel items" with Healing Draught (red potion) and Smelling Salts (dust icon); the Inventory has no Use button for them, the tooltip/hint says to use them in a duel.
- [x] V2 `/ggd duel bot`, pick 2+ companions: on my turn the bag button is active; click it: two item icons with count badges (3), nothing overlaps; Back returns to the main menu.
- [x] V3 Healing Draught at full health: greyed, tooltip "Already at full health."; after taking a hit: click it -> the item icon pops, green bubbles rise, +N, the bar fills; the count drops to 2; the bot acts next.
- [x] V4 Smelling Salts with nobody fainted: greyed ("No companion of the team has fainted."). After one of mine faints and is replaced: click it -> round 3D portraits of the team, only the fainted one is gold and clickable (others greyed, tooltip says why); Back returns to the items; pick the fainted one -> a gold ring, it is back (team dot green), my active model does not change.
- [x] V5 After 3 item uses the bag button is greyed with a red mark: "No battle items left this fight."
- [x] V6 `/reload` after the fight: the counts stay as used (no item came back, none lost twice).

## Accepted gaps
- V1-V6: confirmed by the user's QA run ("worked as expected reloaded", 2026-12-10 11:56). The saved log (written 11:54) shows the Healing Draught use; the Smelling Salts use is not in that file (its count there is still 3), so it rests on the user's word.
- RF1's desync-after-send case stays READ-ONLY (by code): accepted with the QA run on 2026-12-10.
