# Boss book reveal after the catch

Status: draft (verifying) | Since version: next minor (1.16.0) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Catching a dungeon boss gives the book of its boss move (the first win no longer drops it). After the catch
animation the book grows out of the rope in a holy aura: a breathing gold ring, circling sparkles, light motes rising.
A click on the book plays a flash and a gold burst, the book shrinks away, and a big "You received" with the book's
name in its rarity colour shows; the window closes by itself about 2.6 s later.

## How to use
- UI: beat a dungeon boss, click the rope in the catch window, then click the book (hover: its tooltip). A second
  click or X closes at once. Escape, X or a fight during the reveal close the window: the book stays in the bags.
- Chat: "You received <book>." once per catch (also when closed early); a full stack (99): "<book>: not received,
  your stack is full." and the catch still happens.
- Dev: `/ggd dungeon reveal [key] [n]` opens the catch window of boss n (default ragefire 1) as a preview: the rope
  click plays the catch and the reveal, but nothing is caught or given (the chat line ends with "(preview)").

## How it works
- Data (SavedVariables): no change. `AzeCaught.DungeonCatch` gives the book with `Items.Give(id, "dungeoncatch")` right
  after the catch is stored and returns `book` (given) or `bookFull` (stack full); the `dungeon.catch` journal line
  carries `book`/`bookFull`. `DungeonRun.Finish` no longer gives a book.
- Messages: no change (local only).
- Modules: `Core/Minigames/AzeCaught.lua`, `Core/Minigames/DungeonRun.lua`, `UI/NpcDuelButton.lua` (old chat line
  removed), `Core/View/Model.lua` (`DungeonCatchLayout` rects `book`, `aura`, `hint`, `receivedTitle`, `receivedName`,
  `states`), `UI/Animate.lua` (`Orbit`, `StopOrbit`, `Orbiting`), `UI/DungeonCatch.lua` (stages, `Reveal`, `Receive`,
  `Preview`, `Stage`), `UI/DungeonDev.lua` (`reveal`).

## Localization
deDE: "You received", "You received {book}.", "{book}: not received, your stack is full.", "Click the book to take
it." Book names come from the shipped ability data.

## Limits and known issues
- A reload during the reveal skips the chat line (the book is in the bags already).
- Bosses beaten in an older build (book dropped on the win) give the book again at their catch (decision D2).
- Bosses caught before this version give nothing new.

## Changelog line
- Dungeon bosses: the catch gives the boss's book, revealed in a holy aura; click it for a big "You received".
- Player line (GuildGames ChangeLog.lua at release, <= 90 characters): Catching a dungeon boss now gives its book, with a holy reveal.
