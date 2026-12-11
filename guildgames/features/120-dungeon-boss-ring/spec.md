# 120 Dungeon boss ring: spec

- Status: verifying
- Created: 2026-12-11
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | split from [115](../115-dungeon-bubble-and-boss-ring/spec.md); opened by 115, starts 121/116

## Goal
A click on the dungeon bubble (115) opens the dungeon's bosses as round portraits on a ring, flying in one after another; each shows whether it is beaten, next (clickable) or locked.

## Background (what is known before this feature)
- Round portraits: `PetView.Portrait`, the trophy shelf (`Panel.ShelfLayout`, `UI/AzeCaughtPanel.lua`).
- Animations: `UI/Animate.lua` (`FadeIn`, `Pulse`, `Glow`, `Tween`, `Burst`).
- Bosses and order: 119 `DungeonData`; progress: 116.

## Requirements
- R1 Ring: the dungeon's bosses fly in one after another (animation) and stand on a ring as round portraits (their
  model). Escape or a click outside closes it; combat closes it.
- R2 States: beaten (colour + check), next (glowing, clickable), locked (greyed, lock icon). Tooltip: name, level,
  beaten date.
- R3 Only the next boss is clickable; the click opens 121's dialogue (then 116's duel).
- R4 Layout: no overlap for 1 to 19 bosses (Blackrock Depths 19): the ring grows or pages; pure layout + overlap
  test (`docs/ui-rules.md`).

## Non-goals
- The bubble (115), the dialogue (121), the fight (116).

## Design
- `UI/DungeonRing.lua` (new): `Ring.Layout(count)` pure, the frame, the fly-in, states from 116's progress.
- Data shape: none. Pure parts in `Core/View/Model.lua`: `DungeonRingLayout(count)`, `DungeonRingStates(count,
  beaten)`, `DungeonRingBossLines(boss, state, details)`; test `tests/test_dungeon_ring.lua`.
- Pure logic in `Core/Minigames/` or `Core/Data/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `Ring.Layout(count)` + overlap tests for 1..19. Verify: `luajit tests/run.lua`.
- [x] T2 (M): ring frame, fly-in, three states, tooltip. Verify: load smoke; in game screenshot.
- [ ] T3 (S): DE, docs; in game: ring in Blackrock Spire, next boss glows, others locked.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: combat starts while the ring is open -> closes, no protected-frame error. T2.
2. RF2: a boss model that fails to load -> a fallback portrait, no empty circle. T2.
3. RF3: the fly-in animation is interrupted by a close -> no leftover tween or frame. T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (local only, nothing sent).
- [x] Stored data: none (progress is read from 116 when it exists).
- [x] Trust model: n/a: no peer data.
- [x] Localization: only ids/keys stored; texts EN/DE through `Text[...]`; boss names from the shipped data per language.
- [x] Load order: `UI/DungeonRing.lua` right after `UI/DungeonBubble.lua` (after PetView, Animate, ModelView).
- [x] Packaging: no dev tool shipped; `features/` ignored; `tools/pipeline.json` `ship` unchanged.
- [x] UI layout: `docs/ui-rules.md` (no overlap, icons first, particles for actions), overlap test for 1..19.
- [x] 3D models: portraits through `PetView.Portrait` / `UI/ModelView.lua`.
- [x] Tests: listed in Tasks.
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: a click shows all bosses round, similar to the round UI, with an animation. (user)
- 2026-12-11: split from 115 (user: split the features further). (user)

- 2026-12-11: one ring for every size, no pages: the portrait shrinks (72 px up to 8 bosses, 60 up to 12, 52 above)
  and the radius grows until neighbours keep 14 px; Blackrock Depths (19) is 513 px square. (claude, T1)
- 2026-12-11: until 116 exists the progress comes from `addon.DungeonProgress.Get(key)` when present, else nothing is
  beaten (the first boss is next); until 121 exists the next boss's click writes one chat line. (claude, T2)
- 2026-12-11: the beaten day is formatted in the UI (`date`), the Model takes the text (Model stays pure). (claude)

## Open questions
- none
