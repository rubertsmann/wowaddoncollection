# 124 Dungeon browser: spec

- Status: done
- Created: 2026-12-11
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | builds on [119](../119-shipped-dungeon-boss-data/spec.md) (data), [120](../120-dungeon-boss-ring/spec.md) (ring), [116](../116-dungeon-boss-duels-in-order/spec.md)/[117](../117-catch-a-dungeon-boss-after-the-win/spec.md) (progress, catches)

## Goal
From the AZEcaught panel, the player opens a full-screen pannable map of every Classic dungeon (and raid), each drawn as the same boss ring
as inside the dungeon, to see their own results and scout what is supported, without being able to start a fight.

## Background (what is known before this feature)
- 19 dungeons are shipped (`Core/Data/DungeonData.lua`, 172 bosses); the raids (MC, Onyxia, BWL, ZG, AQ20, AQ40,
  Naxx) have an instance id in `Dungeons.INSTANCES` but no data (`tests/test_dungeon_data.lua` `RAIDS_WITHOUT_DATA`).
- Why no raids: 119 left it as an open question ("for now no, to confirm"); it was never answered. Practical
  reasons then: 114's roster/encounter sources were only reviewed for 5-player dungeons, raid bosses have 10-15+
  encounters with group mechanics (118 non-goal), boss teams use dungeon trash, and the ring was sized for up to 19.
- Results already stored per character: `caught.dungeons[key] = { beaten = { npc = time }, got = { npc = time } }`
  (`Core/Minigames/DungeonRun.lua`: `Progress`, `PendingCatch`). Ring layout: `Model.DungeonRingLayout(count)`;
  ring states: `Model.DungeonRingStates`; portraits: `PetView.Portrait` (3D, through `ModelView`).

## Requirements
- R1 Open: a small dungeon icon button right after the "Duels" tab in the AZEcaught collection tabs opens the
  browser as a full-screen view; Escape, the close button or combat close it and the panel is there again. It does
  not open in combat (like the boss ring).
- R2 Map: every dungeon is one icon (its emblem, name below, `beaten/total` badge) on a canvas ordered by level
  range; no boss portraits on the map. Drag pans the canvas like the world map. The canvas is bounded: panning stops
  softly at its edges (a small overshoot that springs back), never past the last icon.
- R2a Open one ring: a click on a dungeon icon loads that dungeon's ring (`Model.DungeonRingLayout`, same look as
  120: emblem, name, progress, portraits clockwise in fighting order, flying out of the icon) centred on the icon;
  the map pans so the whole ring is on screen. A click on another icon closes the open ring and opens the new one; a
  click on the open dungeon's icon or on empty map (outside the ring's disc) closes the ring. At most one ring is
  open at any time. The icons under the open ring's disc hide, the others dim and stay clickable.
- R3 Results per boss (the ring's states): beaten and caught (green ring + check), beaten and not caught yet
  (rope), next (gold ring, no glow, not clickable), locked (dimmed + lock). Per dungeon (on its icon, before the
  ring is opened): `beaten/total` badge, a rope badge when a catch waits, a crown when every boss is caught;
  tooltip with `beaten/total`, `caught/total`. Tooltip per boss: name, level and rank,
  its boss move (118), beaten date, caught date.
- R4 Scouting: dungeons without data (the raids) stand on the map as a greyed icon with a lock (a click opens nothing) and a "not
  supported yet" tooltip; a supported dungeon's tooltip shows its level range, boss count and whether the instance
  id was confirmed in game.
- R5 No actions: nothing in the browser starts a dialogue, a duel or a catch (the 120 "next" glow is shown as a
  marker, not as a button). A test guards that the browser module never calls `DungeonDialogue.Open`,
  `DungeonCatch.Open` or the duel start.
- R6 Performance: the map draws only icons (one texture + two text/badge regions per dungeon, built once). 3D
  portraits exist only for the one open ring, from one pool per portrait size (at most 8 at 72 px, 12 at 60 px, 19 at
  52 px, so 39 model frames ever); switching rings reuses them, never builds new ones. Panning never builds frames.
- R7 Focus: opening while inside a supported dungeon centres the map on that dungeon and opens its ring;
  otherwise the map centres on the dungeon of the player's level band with no ring open.

## Non-goals
- Raid boss data and raid duels (a later raid feature with its own id, decided).
- Guild results (other members' progress); no message is sent.
- Fighting, catching or teaching from the browser.

## Design
- `UI/DungeonBrowser.lua` (new): the full-screen frame (on `UIParent`, `FULLSCREEN_DIALOG` strata, in
  `UISpecialFrames`), clipped view, canvas, drag, icons, tooltips. Reuses the boss ring's drawing (one helper per
  job): `UI/DungeonRing.lua` now has `DungeonRing.NewBody(frame, options)` / `ShowBody` / `StopBody` / `SlotCount` /
  `ShowLines`; the in-dungeon ring passes `onClick` + `clickable`, the browser passes neither (no OnClick at all).
- `Core/View/Model.lua` (pure): `DungeonBrowserLayout(entries)` -> icon rects on the canvas (level order, spacing
  wide enough that the largest ring opened on any icon stays inside the canvas), canvas size;
  `DungeonBrowserRange` / `Clamp` / `Rubber` for the bounded pan with a soft edge; `DungeonBrowserFocus(layout, index,
  view)`; `DungeonBrowserStart(entries, inside, level)`; `DungeonBrowserEntries(locale)` (supported + raids, with
  results); `DungeonBrowserCovered` / `OnDisc` / `Disc` (icons under the open ring, clicks on its disc);
  `DungeonBrowserIconLines`, `DungeonBrowserSummary`; `DungeonRingBossLines` got `details.browse` (no "Click" lines,
  boss move, caught day).
- `Core/Minigames/Dungeons.lua`: `List()`, `RAIDS` (keys, EN/DE names, levels), `CONFIRMED` (389, 229).
- `Core/Minigames/DungeonRun.lua`: `Caught(key)` accessor (the `got` table, read only).
- `UI/AzeCaughtPanel.lua` (section tabs 94 -> 86 px, then a 22 px dungeon icon button), `Locales/deDE.lua`, `GuildGames.toc`.
- Data shape change: none. Message shape change: none.
- Pure logic in `Core/View/Model.lua` and `DungeonRun`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `DungeonBrowserEntries` + `DungeonRun.Caught`, results per dungeon/boss, raids as without-data
  entries. Verify: `tests/test_dungeon_browser.lua`.
- [x] T2 (M): `DungeonBrowserLayout` + `Clamp` + `Focus`; overlap test (no two icons, names or badges touch, 2 px
  gaps; the ring of every dungeon, opened on its icon, lies inside the canvas), clamp test (any drag ends with the view inside the canvas; a canvas
  smaller than the screen is centred). Verify: `luajit tests/run.lua`.
- [x] T3 (M): split the ring body (`DungeonRing.NewBody`/`ShowBody`) out of the ring frame, non-interactive mode; 120's ring unchanged.
  Verify: existing `tests/test_dungeon_ring.lua` + in game ring in a dungeon still works.
- [x] T4 (L): `UI/DungeonBrowser.lua`: frame, drag pan, icons, one-ring open/switch/close with the fly-out,
  portrait pools per size, tooltips, open/close, focus.
  Verify: load smoke; no-action guard test (R5); in game screenshots.
- [x] T5 (S): the `Dungeons` tab next to `Duels`, DE strings. Verify: `tests/test_locale*` + in game.
- [x] T6 (S): docs (README, CHANGELOG, doc.md; GuildGames has no docs/status.md); in-game QA steps in verify.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: model frames leak when switching rings fast (a click on another icon while the fly-in runs) -> the old
   tween is stopped, its portraits go back to the pool, the pools never grow past 39 frames. Pinned by: T4 (test "a click opens one ring at a time ...").
2. RF2: screen sizes: a full-screen view on a small or very wide screen (UI scale) -> canvas smaller than the view
   is centred, larger is clamped; the edge rings are fully reachable. Pinned by: T2.
3. RF3: stale or broken `caught.dungeons` (a boss id no longer in the data, a dungeon key renamed) -> counted as
   nothing, never an error. Pinned by: T1.
4. RF4: a click on a portrait that would open the dialogue or catch through the shared ring code -> R5 guard.
   Pinned by: T3, T4.
6. RF6: a drag that ends on an icon -> pans only, opens no ring (a click is a press and release without movement
   beyond a few pixels). Pinned by: T4.
5. RF5: the browser and the in-dungeon ring at once -> opening the browser closes the ring; the bubble is under
   the full-screen browser, so the ring cannot open over it; combat closes the browser. Pinned by: T4.

## Cross-cutting checklist (answer every line; "n/a" with a reason is fine)
- [x] Protocol: unchanged: local only, nothing sent.
- [x] Stored data: no schema change; reads `caught.dungeons` only.
- [x] Trust model: n/a: no peer data.
- [x] Localization: only keys/ids; texts through `Text[...]`, boss and dungeon names from the shipped data per locale.
- [x] Load order: `UI/DungeonBrowser.lua` after `UI/DungeonCatch.lua` (needs DungeonRing at run time only); dev TOC regenerated.
- [x] Packaging: one new UI file inside the shipped `UI/`; `features/` stays ignored.
- [x] UI layout: pure layout + overlap test for the icon map (all, one, raid only, deDE) and every ring opened on it;
  the open ring is a higher layer over the icons on purpose, the icons under its disc hide; icons first: states as ring colours, checks, ropes,
  locks; text only in tooltips, ring title and `x/y` line (`docs/ui-rules.md`).
- [x] 3D models: `PetView.Portrait` / `ModelView` views from a pool with a journal `area = "dungeonBrowser"`;
  `tests/test_model_view.lua` guard.
- [x] Tests: new `tests/test_dungeon_browser.lua`: empty progress, all caught, broken stored table, raids without
  data, clamp at every edge and screen size, every ring opened on its icon inside the canvas, fast switching between rings.
- [x] Docs: README, CHANGELOG, doc.md (no docs/status.md in GuildGames).

## Decisions (user answers and design choices, newest last)
- 2026-12-11: map-like pannable canvas with every dungeon as the same radial ring as inside, no fights from there.
  (user)
- 2026-12-11: no catching either: a waiting catch shows the rope icon as information only; catching stays inside
  the dungeon like the fight. (claude; the user did not object)
- 2026-12-11: raids appear as locked "not supported yet" rings so scouting shows them; their data is not part of
  this feature. (user, confirmed below)

- 2026-12-11: raids stay locked "not supported yet" rings here; raid data and duels become their own later feature (125 was taken by ProfessionShare).
  (user)
- 2026-12-11: bounded canvas panned like the world map, not wrap-around. (user)
- 2026-12-11: entry is a tab next to "Duels" in the AZEcaught panel that opens a big full-screen view. (user)

- 2026-12-11: the map shows one icon per dungeon; a click loads only that dungeon's ring, a click on another
  switches to it (one ring at a time), for performance. (user)
- 2026-12-11: no mouse-wheel zoom: with icons on the map one scale is enough. (claude)

- 2026-12-12: Escape closes the whole browser at once (the client closes every special frame together, a two-step
  Escape would need keyboard capture that is restricted in combat). (claude)
- 2026-12-12: the browser does not open in combat and combat closes it, like the boss ring: a full-screen view must
  never hide a fight. (claude)
- 2026-12-12: the open ring takes no mouse except its portraits, so drags on the disc pan and the dimmed icons
  outside it stay clickable; icons under the disc hide; a click on the disc keeps the ring. (claude)
- 2026-12-12: portraits are pooled per size (the ring's three sizes), at most 39 model frames ever, instead of one
  pool of 19 that would have to resize. (claude)
- 2026-12-12: the prod data the user requested from guild members (live SavedVariables, `db.creatures.collected`:
  280 entries from 2 members, `learned`: 86) contains no raid creature; raids stay locked. (data)

## Open questions
- none
