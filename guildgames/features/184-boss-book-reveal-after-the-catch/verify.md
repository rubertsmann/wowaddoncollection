# 184 Boss book reveal after the catch: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 774 passed, 5 failed (2 from other uncommitted Survivor work, 3 by this change before the tests were updated)
Result after work:    `luajit tests/run.lua` -> 781 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | the catch gives the boss's book | test_dungeon_catch.lua "boss books: the catch gives the boss's book once, the win none ..." | OFFLINE | 781 passed, 0 failed | pass | 2026-12-19 |
| R2 | the win gives no book; old chat line gone | same test (`win(...).book == nil`), test_dungeons "beat" (count 1); locale lint (old key removed) | OFFLINE | 781 passed | pass | 2026-12-19 |
| R3 | stored before the animation, never twice | test_dungeon_catch.lua window test "the book is in the bags before the animation", second Throw / second catch refused | OFFLINE | 781 passed | pass | 2026-12-19 |
| R4 | book with holy aura until clicked | test_dungeon_catch.lua window test (stage "reveal", orbit running); look in game | OFFLINE + IN-GAME | user ran `/ggd dungeon reveal` (enUS): "works as expected"; aura fixed, then "looks good" | pass | 2026-12-19 |
| R5 | click: effect, big text, auto close | test_dungeon_catch.lua window test (Receive -> "received", closes after tweens; second click closes); look in game | OFFLINE + IN-GAME | user report in chat: "looks good" (enUS) | pass | 2026-12-19 |
| R6 | chat line every time | test_dungeon_catch.lua window test (once after click; Escape mid-animation; X during reveal) | OFFLINE | 781 passed | pass | 2026-12-19 |
| R7 | full stack: catch, no reveal, chat line | test_dungeon_catch.lua "the book reveal: ..." full stack part; boss books test `bookFull` | OFFLINE | 781 passed | pass | 2026-12-19 |
| R8 | no boss move: no reveal | test_dungeon_catch.lua "the book reveal: ..." no-move part | OFFLINE | 781 passed | pass | 2026-12-19 |
| R9 | no retroactive book | READ-ONLY: the book is only given inside `DungeonCatch`, which refuses caught bosses | READ-ONLY | code | | |
| R10 | enUS/deDE, overlap in every state | locale lint; test_dungeon_catch.lua overlap test over `layout.states` | OFFLINE | 781 passed | pass | 2026-12-19 |
| RF1 | Escape/combat/reload mid-reveal | test_dungeon_catch.lua Escape mid-animation, X and combat during reveal: book kept, aura stopped, no tween left | OFFLINE (reload: NOT-VERIFIED) | 781 passed | pass | 2026-12-19 |
| RF2 | double Throw / reopen | test_dungeon_catch.lua window test (Throw false while playing and in reveal; Open refused after catch) | OFFLINE | 781 passed | pass | 2026-12-19 |
| RF3 | stack 99 | see R7 | OFFLINE | 781 passed | pass | 2026-12-19 |
| RF4 | longest German book name | rects are one line with SetWordWrap(false) (client truncates with "..."); look in game with deDE | NOT-VERIFIED | needs in-game look | | |
| RF5 | particle counts | test_games_ui "an orbit circles its anchor from fixed pools ..." (caps 24/12, reuse, stop hides) | OFFLINE | 781 passed | pass | 2026-12-19 |

## In-game checklist (things only the user can do)
- [x] `/reload`, then `/ggd dungeon reveal ragefire 1`: the catch window opens; click the rope -> the catch animation,
  then the book grows out of the rope with a ring, gold arcs turn around it, sparkles circle, motes rise. Hover: tooltip
  with "Learned from Oggleflint in Ragefire Chasm." and "Click the book to take it."
- [x] Click the book: flash, gold burst, the book shrinks, big "You received" + "Tome: Oggleflint's Onslaught" in its
  rarity colour, nothing overlaps; the window closes after ~2.6 s; chat "You received ... (preview)".
- [ ] `/ggd dungeon reveal ragefire 2` and press Escape during the reveal: no sparkles left behind; open it again: clean.
- [ ] A real catch (`/ggd dungeon beat ragefire 1`, `/ggd dungeon catch ragefire 1`): the book is in the bags (Items tab).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
