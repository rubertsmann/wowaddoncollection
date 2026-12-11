# 117 Catch a dungeon boss after the win: spec

- Status: verifying
- Created: 2026-12-11
- Target version: next GuildGames minor (with 114-117)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | split from [114](../114-dungeon-duels-at-the-meeting-stone/spec.md)

## Goal
After a won dungeon boss duel (116) a catch window opens: the boss's model and a rope symbol to click; the throw plays an animation and a roll decides whether the boss joins my companions.

## Background (what is known before this feature)
- The rope icon and its ring colours (`Core/Game/Catcher.lua` `ColorRing`, `StyleIcon`), the throw/escape effects
  (`/ggd caught effect`), `AzeCaught.Chance` and `RARITY_MALUS` (087), trap catches (`AzeCaught.TrapCatch`).
- 3D models only through `UI/ModelView.lua`.

## Requirements
- R1 Window: opens after a won dungeon boss duel; shows the boss's model (ModelView preset) and a rope button like
  the catch icon; closing it without clicking gives up this attempt.
- R2 Throw: a click plays the rope throw animation on the model (`Animate`, particles per `docs/ui-rules.md`), then
  the boss shrinks into the rope with a burst (it always succeeds, R3).
- R3 Catch rule: the **first** win against a boss always catches it (the click only plays the catch); later wins
  open no catch window. The right to the catch is stored at the win, so a reload before the click keeps it.
- R4 Success: the boss joins my companions like a trap catch: npc id, name, look, creature type, `worldboss`
  classification, origin = the dungeon; caught list and Collection show it.
- R5 A boss already caught (or released later) gives no second catch.

## Non-goals
- Catching trash; catching in the open world (unchanged).

## Design
- Data (per character, `caught.dungeons[key]`): next to `beaten = { npc = time }` a new `got = { npc = time }`
  (the boss's catch was done). A catch is **pending** while a boss is beaten and not in `got`: the right comes from
  the stored win, so a reload, closing the window or a win from 1.8.0 (before this feature) keeps it.
  `DungeonRun.SanitizePersisted` keeps `got` like `beaten`; 1.8.0 drops it (a downgrade only re-opens the catch).
- `Core/Minigames/DungeonRun.lua` (pure): `PendingCatch(key, index)` (true/false), `Pending(key)` (places).
- `Core/Minigames/AzeCaught.lua`: `DungeonCatch(key, index, myName, now)`: refuses "boss", "notbeaten", "caught"
  (in `got`), "readonly", "rosterfull"; otherwise NoteFound (name, level, look, creature type), the collection entry
  becomes `worldboss`, `recordCatch` (count, reward like a trap catch, companion when none is active), `got[npc]`,
  companion `info.dg = key`. Journal `dungeon.catch`.
- `CleanInfo` keeps `dg` (a dungeon key); `CatchOrigin` returns it third; the origin line names the dungeon. Older
  builds drop `dg` (CleanInfo rebuilds info) and keep the companion.
- `UI/DungeonCatch.lua` (new, after `UI\DungeonDialogue.lua`): the window (DIALOG, Escape closes, a close button):
  title, the boss's round portrait (`PetView.Portrait`, type-icon fallback), the rope button (rope icon in a gold
  ring, glowing, tooltip). Click: the catch is stored first, then the rope flies to the boss, a ring and a burst,
  the portrait shrinks into the rope, a chat line; the window closes by itself. `OpenWhenFree(key, index)` waits until
  the duel view has closed (no overlap).
- `UI/NpcDuelButton.lua` `FinishDungeon`: a first win opens the window (OpenWhenFree).
- `UI/DungeonRing.lua` + `Model.DungeonRingStates`: a beaten boss with a pending catch is state `catch` (rope
  badge, glow, clickable: opens the window); tooltip line "Not caught yet. Click: catch.".
- Pure logic in `Core/Minigames/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): `PendingCatch`, `DungeonCatch`, `got`, `info.dg`; tests (pending after the win, catch once, reload,
  released, read-only, older data, sanitize).
- [x] T2 (M): the window, rope button, throw/catch animation, OpenWhenFree; the ring's `catch` state; tests.
- [ ] T3 (S): docs, DE (done); dev commands `/ggd dungeon state|ring|talk|beat|catch|reset`; in game: win -> window -> catch -> the boss in the caught list with its model.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: reload between win and click -> the catch is still pending and happens once; closing the window without a
   click keeps it pending (no lost boss). T1.
2. RF2: an older build loads a dungeon-caught companion -> kept, no error. T1.
3. RF3: the boss's model id is wrong -> a fallback look, not an empty model. T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (local only: `caught.dungeons`, companion `info.dg`; nothing sent).
- [x] Stored data: `got` (DungeonRun.SanitizePersisted), `info.dg` (CleanInfo); schema unchanged: 1.8.0 drops both and keeps the companion.
- [x] Trust model: n/a: no peer data.
- [x] Localization: only ids/keys stored; 7 new DE keys; boss names from the shipped data per language.
- [x] Load order: `UI\DungeonCatch.lua` after `UI\DungeonDialogue.lua` (uses DungeonRun, AzeCaught, PetView, ModelView, Animate).
- [x] Packaging: dev commands live in UI/DungeonDev.lua (inert outside the dev build); `ship` unchanged.
- [x] UI layout: Model.DungeonCatchLayout overlap test; the rope is an icon with a tooltip; particles on open, throw, hit and catch.
- [x] 3D models: `PetView.Portrait` (type-icon fallback).
- [x] Tests: tests/test_dungeon_catch.lua (5), test_dungeon_ring.lua, test_dungeons.lua (dev commands).
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: after a successful fight a new window where you click a rope-like symbol to catch, with an animation.
  (user)
- 2026-12-11: the first win always catches the boss; later wins nothing. (user) So no escape animation is needed;
  the throw always succeeds. (claude)

- 2026-12-11: the catch right is the stored win (`beaten` without `got`), so bosses beaten in 1.8.0 can still be
  caught (they cannot be fought again). (claude)
- 2026-12-11: a closed window keeps the catch pending; the ring shows the boss in a `catch` state to open it again. (claude)
- 2026-12-11: the window opens after the duel view has closed, never on top of it. (claude)

## Open questions
- none
