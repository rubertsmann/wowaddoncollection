# 115 Dungeon bubble: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 614 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 618 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | listener: shown inside a dungeon with data, hidden elsewhere | `tests/test_dungeon_bubble.lua` "only inside a dungeon with shipped bosses ..." and "shown inside, hidden in combat and outside ..." (fake frames, the real events) | OFFLINE | `618 passed, 0 failed` | pass (offline) | 2026-12-11 |
| R1 | the same in the game | in-game checklist 1, 4 | IN-GAME | user report: "works as expected" | pass | 2026-12-11 |
| R2 | spot: default lower middle, saved, kept on screen; combat hide | `tests/test_dungeon_bubble.lua` "the saved spot is cleaned ..." and "... the drag saved ..." | OFFLINE | `618 passed, 0 failed` | pass (offline) | 2026-12-11 |
| R2 | look (glow, ring, icon), drag, tooltip in the game | in-game checklist 1-3, 5 | IN-GAME | user report: shows and clicks; after the glow fix "works as expected" | pass | 2026-12-11 |
| R3 | a click lists the bosses in order (until 120) | `tests/test_dungeon_bubble.lua` "the tooltip names the dungeon ..." and the click in "shown inside ..." | OFFLINE | `618 passed, 0 failed` | pass (offline) | 2026-12-11 |
| RF1 | reload / loading screen inside: back | the PLAYER_ENTERING_WORLD case in "shown inside ..."; in the game: checklist 2 | OFFLINE | `618 passed, 0 failed` | pass (offline + in game) | 2026-12-11 |
| RF2 | combat: hides, back after, no protected-frame error | "shown inside ..." (REGEN_DISABLED, the client flag, REGEN_ENABLED); the bubble is a plain button, never protected | OFFLINE | `618 passed, 0 failed` | pass (offline + in game) | 2026-12-11 |
| RF3 | dungeon without data / unknown id: no bubble, no error | "only inside a dungeon with shipped bosses ..." (Molten Core 409, id 9999, nil) | OFFLINE | `618 passed, 0 failed` | pass | 2026-12-11 |
| RF4 | dragged off screen: clamped | "the saved spot is cleaned ..." and the drag in "shown inside ..." (5000, -40 -> the screen edge) | OFFLINE | `618 passed, 0 failed` | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [x] 1. Restart the game (the TOC changed), enter Ragefire Chasm or Blackrock Spire: a round glowing bubble shows in
  the lower middle of the screen; hover: the dungeon name and "N bosses, fought in order".
- [x] 2. Drag it elsewhere, `/reload`: it comes back at the new spot.
- [x] 3. Click it: one chat line with the bosses in fighting order (names in the client language).
- [x] 5. Ctrl-click it: it disappears; leave and enter again: it is back.
- [x] 4. Pull a mob: the bubble hides; after the fight it is back. Leave the dungeon: it is gone.
- Evidence: the journal lines `[dungeon.bubble] the dungeon bubble shows` (SavedVariables) or a screenshot.

## Accepted gaps
- none
