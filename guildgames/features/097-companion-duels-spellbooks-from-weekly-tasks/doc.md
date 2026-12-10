# Companion duels: spellbooks from weekly tasks

Status: done | Since version: 1.6.0 (planned) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every duel ability has a spellbook ("Tome: Ember Spit"). A book teaches a companion its ability in place of one of
its 4 moves; the old move and the book are gone for good. Six weekly goal tasks pay a book (common, rare or epic) on
top of their AzeCoin, the same book for every member that week. Weekly and run podiums pay 50% more.

## How to use
- AZEcaught > **Abilities** (book icon, second tab): one companion at a time (arrows), its type, weakness and
  resistance, its 4 move cards and my spellbooks (tick: known; red cross: cannot be taught to this one).
- Click a card -> dialog: choose a book -> old and new card side by side (green/red arrows for power, accuracy,
  cooldown), the warning, Learn. Back, Cancel, the X and Escape keep everything.
- Inventory > Spellbooks lists the books (no Use button); the Companion view shows the 4 moves as icons (click: Abilities).
- Challenges panel: a book task's row shows its book icon (tooltip). Completing it prints "You got Tome: ...".
- Dev build: `/ggd duel book <ability id> | random | all` gives books; `/ggd duel icons` checks the view's icons.

## How it works
- Data (SavedVariables): books are items in `db.caught.items` (`tome<AbilityId>` -> count); a companion's moves in
  `roster[uid].mv` (096). No schema change. Book rewards share the goal task's paid mark `"<id>:<weekKey>"`.
- Messages: no change (books are local; learned moves travel in the duel team message, 096).
- Modules: `Core/Minigames/DuelAbilities.lua` (`TeachRefusal`, `Teach`, `OfRarity`, `TypeOf`, `HasDamage`, `TYPE_TEXTS`,
  `RARITIES[].bookPrice`, optional `retired`), `Core/Minigames/Items.lua` (`RegisterBook`, `BookID`, `Give`, kind
  `spellbook`, `unlisted`), `Core/Data/Challenges.lua` (`book` field, `BookFor`, payout), `Core/View/DuelModel.lua`
  (`DuelMoveStats`, `DuelLearnersText`, `DuelMoveCompare`), `UI/AbilitiesView.lua` (view + teach dialog, all from
  `AbilitiesView.Layout`), `UI/AzeCaughtPanel.lua` (sixth tab, move row), `UI/ShopView.lua`, `UI/ChallengesView.lua`,
  `Core/Game/ChallengeTracker.lua`, `UI/DuelDev.lua`.
- Book pick: `Challenges.BookFor(week, task)` = `DuelAbilities.OfRarity(rarity)[Seed(week .. ":" .. task) % n + 1]`.

## Localization
Book names ("Tome: {name}"), creature type names, the view's and dialog's texts in deDE. Nothing new on the wire.

## Limits and known issues
- No book shop yet (098): books come only from weekly tasks (and the dev command).
- A type-bound book stays in the inventory until a fitting companion is caught; nothing forgets a move without a book.

## Changelog line
- Spellbooks and the AZEcaught tab Abilities; 6 weekly goal tasks pay a spellbook; podiums pay 50% more.
