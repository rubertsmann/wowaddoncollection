# 184 Boss book reveal after the catch: spec

- Status: verifying
- Created: 2026-12-19
- Target version: next GuildGames minor (1.16.0)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Catching a dungeon boss gives the book of its boss move (118) with a reveal: the book appears in the catch window,
circled by a holy aura, the player clicks it and a big "You received <book>!" text plays.

## Requirements
- R1: Every catchable dungeon boss (all 172 in `BossMoveData`) gives the book of its own boss move
  (`Items.BookID(DuelAbilities.BossMove(npc).id)`) when its catch succeeds (`AzeCaught.DungeonCatch`).
- R2: The book is given once per boss: the first win no longer drops it (122's win drop moves to the catch). The
  NpcDuelButton chat line "<boss> dropped a book" goes away; the win still counts.
- R3: The book is stored together with the catch, before any animation: a reload, Escape, combat or a closed window
  during the reveal never loses it, and it is never given twice (repeat Throw, reopened window).
- R4: After the catch animation (117) the window does not close: the boss's place shows the book icon (rarity border,
  boss-book icon) which flies in / grows from the rope, with a holy aura circling it (gold/white ring arcs rotating
  around the book, soft pulse, a few rising light particles) until clicked.
- R5: The book is a button with a tooltip (the book tooltip incl. 122 flavor "Learned from <boss> in <dungeon>."). A
  click plays the receive effect (flash, gold burst, book pulses and shrinks toward the bags) and shows a big
  centred text "You received" + book name in the rarity colour (two lines, fixed rects, truncated with "...").
  The window closes on its own after a short linger, or at once on a second click / Escape.
- R6: A chat line "You received <book>." is printed in every case (also when the window is closed early), so the
  reward is never only visual.
- R7: Bag stack full for that book (99): the catch still succeeds, no reveal; the chat line says the book was not
  received because the stack is full. Never blocks the catch.
- R8: A boss without a boss move (data gap) skips the reveal and closes as today.
- R9: Bosses already caught before this version give nothing new (no retroactive book). Bosses beaten before this
  version but not caught yet already got the book on the win: see Decision D2.
- R10: English and German texts; layout passes the overlap test in every state (catch, reveal-waiting, received).

## Non-goals
- Raid bosses (still locked), elites / rares / world bosses outside dungeons: they have no boss move.
- No change to the boss moves, the book shop slot (122) or the learn flow of books.
- No new item kind, no change to stored shape.

## Design
- Files touched:
  - `Core/Minigames/DungeonRun.lua` (changed): `Finish` stops giving the book; `result.book` removed.
  - `Core/Minigames/AzeCaught.lua` (changed): `DungeonCatch` gives the book (`Items.Give(id, "dungeoncatch")`) after
    the `got` entry is written, returns `result.book` (id or nil) and `result.bookFull` (true when the stack was
    full); journal `dungeon.catch` gets `book`.
  - `UI/NpcDuelButton.lua` (changed): drop the "dropped a book" chat line.
  - `Core/View/Model.lua` (changed): `Model.DungeonCatchLayout()` gains the reveal rects `book` (64 px, centred on
    the portrait), `aura` (book + 36 px each side), `hint`, `receivedTitle` and `receivedName` (one-line text rects
    below the aura, where the hidden rope was) and `states` (the rects shown in "catch", "reveal", "received").
  - `UI/DungeonCatch.lua` (changed): stages nil/"playing"/"reveal"/"received" (`DungeonCatch.Stage()`); after the
    celebration `Play` calls `Reveal()` when the catch gave a book, else closes as before; `Preview(key, index)` opens
    the window for any boss and plays everything without storing or giving anything;
    `Reveal` shows the book button + aura; `Receive()` (click) plays the receive effect and the big text, then
    lingers and closes. `Close` finishes every new tween too.
  - `UI/Animate.lua` (changed): one new helper `Animate.Orbit(key, layer, anchor, options)` (radius, count <= 24,
    color, period, size, motes <= 12, ring = { path, size, color }): sparkles circling the anchor, light motes rising
    through it and a breathing ring texture (`Ring.tga`, never rotated), from fixed pools per key; `Animate.StopOrbit(key)`
    and `Animate.Orbiting(key)`. Animate has no global particle budget: the pools per key are capped instead.
  - `UI/DungeonDev.lua` (changed): `/ggd dungeon reveal [key] [n]` -> `DungeonCatch.Preview(key, index)`.
  - `Locales/deDE.lua` (enUS keys are the text): "You received", "You received {book}.", "{book}: not received, your
    stack is full.", "Click the book to take it."; the old "{boss} dropped a book: {book}." is gone.
  - `Core/Data/ChangeLog.lua`: at release time (release skill).
- Data shape change: none (`got` and items unchanged; the book is a normal item).
- Message shape change: none (local only).
- Pure logic lives in: `AzeCaught`, `DungeonRun`, `Model` (layout); WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): Move the book from `DungeonRun.Finish` to `AzeCaught.DungeonCatch` (+ `bookFull`), journal field,
  NpcDuelButton line removed. Verify: `tests/test_dungeon_catch.lua` "the catch gives the boss book once",
  "the win gives no book", "a full stack still catches".
- [x] T2 (S): Layout states reveal/received with rects + overlap test (longest German book name).
  Verify: `tests/test_dungeon_catch.lua` "dungeon catch: the window's close button, ... never overlap" (every state).
- [x] T3 (M): `Animate.Orbit` / `StopOrbit` with pool budget. Verify: `tests/test_games_ui.lua` "an orbit circles its anchor from fixed
  pools until stopped" (caps, reuse, stop hides, stop twice).
- [x] T4 (M): `DungeonCatch.Reveal` + `Receive`: book button, tooltip, aura, click effect, big text, linger, close;
  Escape/close/combat during reveal finish cleanly. Verify: `tests/test_dungeon_catch.lua` window cases
  (reveal after Play, click -> received, close/Escape/combat during reveal, full stack, no move, preview).
- [x] T5 (S): Locales enUS/deDE, chat lines (R6, R7). Verify: locale key test.
- [x] T6 (S): Dev command `/ggd dungeon reveal [key] [n]` plays the reveal without a catch (no item given).
  Verify: in game.
- [ ] T7 (S): Docs: 117/122 doc.md notes, README, CHANGELOG, doc.md. Deploy + in-game checklist.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Escape / combat / reload mid-reveal -> book already in the bags, chat line printed, orbit sprites released,
   no stray particles on the next open. Pinned by: T1, T4.
2. RF2: Throw clicked twice or window reopened from the boss ring after the catch -> one book only. Pinned by: T1.
3. RF3: Stack of that book already 99 -> catch succeeds, no reveal, honest chat line. Pinned by: T1, T5.
4. RF4: Longest German book name ("Ansturm von ..." / "Kam Deepfury's Rallying Cry" in deDE) -> fits or truncates
   with "...", no overlap with the rope rect. Pinned by: T2.
5. RF5: Particle budget: aura orbit + celebration bursts at once -> burst cut, never queued, no error. Pinned by: T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, local-only reward.
- [x] Stored data: `Store.SCHEMA` unchanged; the book is a normal item, `got` unchanged.
- [x] Trust model: n/a, no peer data; boss names come from shipped data (ChatSafe as today).
- [x] Localization: only item ids stored; texts through `Text[...]` enUS/deDE.
- [x] Load order: no new file (Orbit lives in `UI/Animate.lua`), TOC unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: pure `Model.DungeonCatchLayout(state)` rects, overlap test per state, book is an icon with a
  tooltip, the big text is the one result line allowed by ui-rules §2 ("one big icon with at most one word" +
  name); effects in the scene layer of the catch window.
- [x] 3D models: the boss portrait stays the existing `PetView.Portrait`; the book is a texture, no new model.
- [x] Tests: T1-T5 cases above.
- [ ] Docs: README, CHANGELOG, doc.md, notes in 117/122 doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-19 D1 (assumed, open for the user): the book moves from the first win to the catch (one book per boss,
  not two). Why: the request says "after catch"; two copies would double the boss-book supply.
- 2026-12-19 D2 (assumed, open for the user): a boss beaten in an older build and caught after this update gives the
  book again at the catch (it already dropped on the win). Why: we cannot tell from stored data whether the old drop
  happened (stack full = none), and a rare duplicate is harmless; avoids a stored flag.

- 2026-12-19 D3: the user said "implement it" without answering Q1-Q3: D1, D2 and the auto-close (Q3, 2.6 s after
  the click; a second click or X closes at once) are taken as decided.

## Open questions (answered by D3)
- Q1: D1 ok, or keep the win drop and give a second book at the catch? (needs: user)
- Q2: D2 ok (possible duplicate for bosses beaten before the update), or skip the book for those? (needs: user)
- Q3: After the click: close automatically after ~2.5 s (planned), or stay open until X? (needs: user)
