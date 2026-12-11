# 124 Dungeon browser: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> `637 passed, 0 failed`
Result after work:    `luajit tests/run.lua` -> `646 passed, 0 failed`

Tests below are in `tests/test_dungeon_browser.lua` unless named otherwise. The UI tests run on fake frames: they
prove the logic, not how it looks or how the client delivers mouse events.

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Dungeon button after Duels opens a full-screen view; Escape, close, combat close it; not in combat | "a click opens one ring at a time ..." (Escape, combat, not in combat); button and look: in-game step 1 | OFFLINE | `646 passed, 0 failed` | pass; look OK in game (user 2026-12-12) | 2026-12-12 |
| R2 | One icon per dungeon by level, drag pans, soft bounded edge | "every dungeon by level ..."; "the pan stays inside the map ..."; feel of the drag: in-game step 2 | OFFLINE | `646 passed, 0 failed` | pass; feel OK in game (user 2026-12-12) | 2026-12-12 |
| R2a | A click opens one ring, another switches, own icon / empty map closes, disc click keeps it | "a click opens one ring at a time ..."; "the open ring hides the icons under its disc ..." | OFFLINE | `646 passed, 0 failed` | pass | 2026-12-12 |
| R3 | Results per boss and per dungeon (beaten, caught, waiting, crown), tooltips | "every dungeon by level ..."; "the icon and boss tooltips ..." | OFFLINE | `646 passed, 0 failed` | pass | 2026-12-12 |
| R4 | Raids locked "not supported yet"; supported: level range, counts, checked in game | "every dungeon by level ..."; "the icon and boss tooltips ..." | OFFLINE | `646 passed, 0 failed` | pass | 2026-12-12 |
| R5 | Nothing starts a dialogue, duel or catch | "a click opens one ring ..." (every portrait of every dungeon pressed and clicked: 0 calls); "the browser's code never calls ..." (source guard) | OFFLINE | `646 passed, 0 failed` | pass | 2026-12-12 |
| R6 | Only icons on the map; portraits only for the open ring, reused per size (<= 39) | "a click opens one ring ..." (no new frames on switching, <= 2 x 39 frames) | OFFLINE | `646 passed, 0 failed` | pass; no stutter reported in game (user 2026-12-12) | 2026-12-12 |
| R7 | Inside a dungeon: its ring opens; else the dungeon of my level | "starts at the dungeon I am inside ..."; UI test with instance 349 | OFFLINE | `646 passed, 0 failed` | pass | 2026-12-12 |
| RF1 | Fast switching leaks no model frames | "a click opens one ring ..." (switch during the fly-in) | OFFLINE | `646 passed, 0 failed` | pass | 2026-12-12 |
| RF2 | Small / wide screens: small canvas centred, edges reachable | "the pan stays inside the map ..."; in-game step 5 (UI scale) | OFFLINE | `646 passed, 0 failed` | pass (logic) | 2026-12-12 |
| RF3 | Broken or stale stored progress counts as nothing | "broken or stale stored progress ..." | OFFLINE | `646 passed, 0 failed` | pass | 2026-12-12 |
| RF4 | Shared ring code cannot click through to dialogue/catch | browser body has no `onClick` (source guard); in-dungeon ring unchanged: `tests/test_dungeon_ring.lua` | OFFLINE | `646 passed, 0 failed` | pass | 2026-12-12 |
| RF5 | Browser and in-dungeon ring at once | opening the browser closes the ring (code); in-game QA run | IN-GAME | user report 2026-12-12: "works perfectly fine ingame" | pass | 2026-12-12 |
| RF6 | A drag ending on an icon only pans | "a click opens one ring ..." (drag 80 px from an icon) | OFFLINE | `646 passed, 0 failed` | pass | 2026-12-12 |
| UI | No overlap, German names | "icons, names and counts never touch ..." (all, one, raid only, deDE); screenshots: in-game step 3 | OFFLINE | `646 passed, 0 failed` | pass; look OK in game (user 2026-12-12) | 2026-12-12 |

## In-game checklist (things only the user can do)
In-game QA run by the user on 2026-12-12: "works perfectly fine ingame" (no screenshots kept).
Dev copy deployed (`python tools/pipeline/deploy.py guildgames`); a TOC change: restart the game, not only `/reload`.
- [x] 1. `/gg` > AZEcaught > collection: a small dragon-head button right after "Duels", tooltip "Dungeons". Click:
  the full-screen map, the panel tabs still fit (German too). Close button and Escape close it.
- [x] 2. Drag the map in every direction: it follows the cursor, stops at the edges with a small give and springs back.
- [x] 3. Icons: 19 dungeons in rows by level, 7 raids last, greyed with a lock; names not cut badly; a dungeon you
  have beaten bosses in shows `x / y`, a green ring, a rope while a catch waits. Screenshot to `evidence/`.
- [x] 4. Click Blackrock Depths (19 bosses), then another dungeon while the portraits still fly: switches cleanly,
  no stutter; the icons under the disc hide. Hover a boss: level, boss move, beaten/caught days, no "Click".
  Clicking portraits does nothing. A click on the disc keeps the ring, on empty map closes it.
- [x] 5. With the smallest UI scale and the largest one, every icon and every ring can be reached.
- [x] 6. Inside a dungeon (e.g. Ragefire): opening the browser starts on its ring and closes the bubble's ring;
  entering combat closes the browser.

## Accepted gaps
- none yet
