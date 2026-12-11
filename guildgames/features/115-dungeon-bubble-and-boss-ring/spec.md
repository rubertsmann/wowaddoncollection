# 115 Dungeon bubble: spec

- Status: verifying
- Created: 2026-12-11
- Target version: next GuildGames minor (with 114-117)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | split from [114](../114-dungeon-duels-at-the-meeting-stone/spec.md)

## Goal
Inside a known dungeon a glowing, draggable bubble appears in the lower middle of the screen; a click opens the boss ring (120).

## Background (what is known before this feature)
- 114 `Dungeons.Inside(Api.DungeonFacts())` names the dungeon from the instance id (389, 229 read in game).
- 114 `Core/Data/DungeonData.lua` (to be generated) gives each dungeon's bosses in fighting order.
- Round portraits exist: `PetView.Portrait`, the trophy shelf (`Panel.ShelfLayout`, `UI/AzeCaughtPanel.lua:1286`).
- Animations: `UI/Animate.lua` (`FadeIn`, `Pulse`, `Glow`, `Tween`, `Burst`).

## Requirements
- R1 Passive listener: on `PLAYER_ENTERING_WORLD` / `ZONE_CHANGED_NEW_AREA` (and after a reload inside) the addon
  checks `Dungeons.Inside`; inside a dungeon with data the bubble shows, elsewhere it hides. No polling.
- R2 Bubble: a round glowing button (dungeon icon, a soft breathing glow), default in the lower middle of the
  screen, draggable, position saved per account and kept on the screen; hidden in combat (shown again after combat);
  tooltip: dungeon name and its number of bosses (the beaten count comes with 116).
  Ctrl-click hides it until the next dungeon visit. (user, 2026-12-11)
- R3 A click on the bubble opens the boss ring (120); until 120 exists it lists the bosses in fighting order in chat.

## Non-goals
- Anything outside dungeons (the meeting stones are no longer needed for this; see 114 Decisions).
- The boss ring (120), the fight itself (116), the catch (117).

## Design
- `UI/DungeonBubble.lua` (new): the bubble, drag, saved position, combat hide, and its own event listener
  (`PLAYER_ENTERING_WORLD` + one recheck 1 s later, `ZONE_CHANGED_NEW_AREA`, `PLAYER_REGEN_DISABLED/ENABLED`).
- `Core/Minigames/Dungeons.lua`: `Dungeons.BubbleDungeon(facts)` (inside a dungeon with shipped bosses).
- `Core/View/Model.lua`: `DungeonBubbleSettings` (clean the saved spot), `DungeonBubbleSpot` (default + kept on
  screen), `DungeonBubbleLines` (tooltip), `DungeonBossListText` (chat list).
- `UI/Helpers.lua`: `UIHelpers.MakeRound` (round mask), used by the bubble's icon.
- Data shape: `db.ui.dungeonBubble = { left, top }` (account, UIParent units), cleaned on every read.
- TOC: `UI\DungeonBubble.lua` after `UI\InnkeeperTab.lua` (both TOCs).

## Tasks
- [x] T1 (M): bubble (glow, drag, saved position, combat hide, listener). Verify: load smoke test; in game.
- [x] T2 (S): texts DE, README, CHANGELOG, doc.md. Verify: locale guard.
- [x] T3 (S): in game: bubble appears in Blackrock Spire, drag + reload keeps the place, hides in combat.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a reload or a loading screen inside the dungeon -> the bubble comes back (listener also on login). T2.
2. RF2: combat starts -> the bubble hides and comes back after combat, no protected-frame error. T1.
3. RF3: a dungeon without data (unknown instance id, hidden id) -> no bubble, no error. T2.
4. RF4: the bubble dragged off screen -> clamped to the screen. T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (local only).
- [x] Stored data: `db.ui.dungeonBubble = { left, top }`; read through `Model.DungeonBubbleSettings` (anything else
  gives the default); older builds ignore the key. No schema change.
- [x] Trust model: n/a: no peer data.
- [x] Localization: only the spot is stored; 3 new texts EN/DE; dungeon and boss names from the shipped data per
  client language.
- [x] Load order: `UI\DungeonBubble.lua` after PetView, Helpers, Animate and the pure modules.
- [x] Packaging: no new dev tool; `features/` ignored; `ship` unchanged.
- [x] UI layout: one icon with a tooltip, nothing else on screen; a pulse on click.
- [x] 3D models: n/a: the bubble shows an icon, no model.
- [x] Tests: `tests/test_dungeon_bubble.lua` (4 tests).
- [x] Docs: README, CHANGELOG, doc.md (GuildGames keeps no docs/status.md).

## Decisions (user answers and design choices, newest last)
- 2026-12-11: entry inside the dungeon by a passive listener on the instance id, not at the meeting stone; a glowing
  draggable bubble in the lower middle; a click shows all bosses round with an animation. (user)
- 2026-12-11: the ring moved to 120 (user: split the features further). (user)

- 2026-12-11: the bubble listens to the events itself (like PetView) instead of `Core/Game/Events.lua`; the spot is
  `{ left, top }` like the companion view; the tooltip shows the boss count (beaten comes with 116); a click lists
  the bosses in chat until the ring (120) replaces it. (design)

## Open questions
- Dungeons with wings in one instance id (Scarlet Monastery 189, Dire Maul 429): one ring per wing needs a wing signal
  (subzone or instance name; to probe). (needs: game)
