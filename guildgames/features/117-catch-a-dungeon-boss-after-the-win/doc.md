# 117 Catch a dungeon boss after the win

## What it does
The first win against a dungeon boss (116) catches it. Once the duel view closes, a window shows the boss's round
portrait and a glowing rope. A click throws the rope: it flies to the boss, a shockwave and sparkles, the boss shrinks
into the rope, a gold and green celebration, and the window closes. The boss joins your companions as a boss
(classification worldboss) with its shipped name, look and creature type; its tooltip says "Caught <date> in
<dungeon>". A catch pays the reward of a trap catch, and the boss becomes the active companion when none is.

Closing the window before the click (X, Escape, combat) keeps the catch: the boss ring shows the boss with a green
ring and a rope badge ("Beaten, not caught yet. Click: catch."); its click opens the window again. Bosses beaten in
1.8.0 can be caught too. A boss is caught once: after a release it does not come back.

## How it works
- `caught.dungeons[key].got = { npc = server time }`: the done catches. A catch waits while a boss is beaten and not in
  `got` (`DungeonRun.PendingCatch`).
- `AzeCaught.DungeonCatch(key, index, me, now)`: refuses "boss", "notbeaten", "caught", "readonly", "rosterfull";
  otherwise NoteFound + the shared catch bookkeeping, `got`, companion `info.dg = key`. Journal `dungeon.catch`.
- The catch is stored before the animation, so a reload or Escape while it plays loses nothing.
- `UI/DungeonCatch.lua`: `OpenWhenFree` (after the duel view closed, at most 120 s), `Open`, `Throw`, `Play`, `Close`.
- Older builds drop `got` and `info.dg` and keep the companion (no schema change).

## Dev commands (dev build)
`/ggd dungeon state [key]`, `ring [key]`, `talk [key] [n]`, `beat [key] [n]`, `catch [key] [n]`,
`reset [key] [catch]`; `/ggd duel win`. See README "Development".

## Limits
- English and German texts; boss names from the shipped data.
- Verified offline; in game: see [verify.md](verify.md).

> Extended by 184: after the celebration the window shows the boss's book in a holy aura until it is clicked
> (features/184-boss-book-reveal-after-the-catch/doc.md).
