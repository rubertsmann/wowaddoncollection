# 097 Companion duels: spellbooks from weekly tasks: spec

- Status: done (in-game QA run; checklist 6-7 accepted open; not committed)
- Created: 2026-12-09
- Target version: 1.6.0 (with 096's engine work)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Depends on: 096, 094 T0 (model view normalization). Used by: 098.

## Goal
Spellbooks, one per ability ("Tome: Flame Lash"), earned from some weekly tasks, teach a companion that ability in
place of one of its 4 moves.

## Requirements
- R1: One book item per ability (100), item kind `spellbook`, id `tome<AbilityId>` (e.g. `tomeFlameLash`), shown as
  "Tome: <ability name>" in the rarity's colour; tooltip: element, power, accuracy, cooldown, description.
  Generated from the ability catalog (one source), not 100 hand-written catalog entries. A type-bound ability's
  tooltip adds "Only: Beast, Demon, Critter" (`DuelAbilities.TYPE_TEXTS`, translated; the client has no id -> name table).
  Books are `unlisted`: not in the Shop list (only weekly rewards and 098's book shop); price per rarity in
  `DuelAbilities.RARITIES[].bookPrice`.
- R2: 6 of the 13 weekly pool entries carry a book (`book = "<rarity>"`): common `bugs20`, `walk2000`, `humans40`;
  rare `elites10`, `kills100`; epic `rares3`. With 4 tasks a week from the rotation that is about 2 books a week.
  Reaching the target pays the book together with the AzeCoin reward, under the same paid mark `"<id>:<weekKey>"`.
  The book: `Challenges.BookFor(weekKey, taskID)` = the abilities of that rarity in catalog order (not retired),
  index `Duel.Seed(weekKey .. ":" .. taskID) % count + 1` (the same book for every member that week).
  Ranks pay +50%: `BEST_REWARDS` 60/40/25 -> 90/60/40, `RUN_REWARDS` 150/100/60 -> 225/150/90 AzeCoin. Legendary
  books come only from the shop (098).
- R3: Books are local items (inventory `db.caught.items`), never sent, not giftable.
- R4: Teaching (UI, sketch: evidence/ui-walkthrough.md):
  - The AZEcaught panel gets a sixth view, "Abilities", right of "Companion" (the six view buttons shrink to 48 px).
    It shows one companion (the active one first, arrows through the roster): model (`PetView.Portrait` from 094 T0, or a
    `ModelView.New(panel, { preset = "portrait", companion = true, area = "abilities" })` view sized by the layout;
    the preset's fallback icon until it renders), type with weakness and
    resistance, its 4 ability cards (2 x 2) and the owned spellbooks (read-only list).
  - Teaching starts only by clicking an ability card. A modal over the panel (like the arena team dialog) opens:
    step 1 choose an owned book (known ones greyed; none: hint + "Go to Shop"), step 2 the old and the new card
    side by side with better/worse values marked and the warning "<move> is gone for good. The book is used up."
    -> Learn. Back, Cancel, Escape and the close button keep everything.
  - The Inventory lists books under "Spellbooks" without a Use button; the tooltip points to Abilities.
- R5: Extra warning in step 2 when the companion would have no damaging move left ("<nick> would have no attack
  left. Fights may end only by the turn limit.").
- R6: Learning uses the book up, replaces the slot in `roster[uid].mv`, writes a journal line; the Companion view's
  fighter block shows the 4 moves (icon + name, tooltip).
- R7: A companion's moves are not changed during a duel or team pick (Teach is refused: "in a duel").

- R8: Clean UI (`docs/ui-rules.md`). `AbilitiesView.Layout()` and the teach modal's layout return all rects; the
  overlap test covers 4 cards, 0 and many books, the longest names. Ability cards: ability icon, element icon in
  the corner, rarity border, cooldown clock badge, power and accuracy as icon + number pairs; a type-bound ability
  shows creature type icons instead of "Only: ..." (names in the tooltip); the compare step marks each value with a
  green or red arrow. The warning texts of R4 step 2 and R5 stay text (they cannot be undone). Learning plays a card
  flip and a Burst in the element colour on the new card.
## Non-goals
- Forgetting without a book, relearning a forgotten move, trading books.

## Design
- `Core/Minigames/Items.lua`: kind `spellbook`, catalog entries generated from `DuelAbilities` (group `spellbooks`),
  effect = open the teach dialog (UI) / `DuelAbilities.Teach(uid, slot, abilityID)` (pure).
- `Core/Data/Challenges.lua`: optional `book` field on weekly pool entries; book pick `Challenges.BookFor(weekKey, taskID)`;
  the reward booked like the AzeCoin reward (paid marks `"<id>:<weekKey>"`, ledger note).
- 3D models: one companion view, built from 094 T0's presets and portrait helper; no model setup of its own.
- `UI/AbilitiesView.lua` (new view, registered in `UI/AzeCaughtPanel.lua` `Panel.VIEWS` after `companion`; buttons 48 px),
  `UI/TeachDialog.lua` (new modal), `UI/ShopView.lua` (books group in the Inventory, no Use button).
- Stored: `roster[uid].mv` (096 T7); books in `items`.
- Message shape: none (books local; the moves travel in 091's team message).

## Tasks
- [x] T1 (M): `DuelAbilities.Teach` (pure: refusal codes known, duel, slot, unknown, type) + `DuelAbilities.CanLearn(abilityID, typeID)` + `roster[uid].mv` sanitize. Verify: test "teach", "teach refused for the wrong type".
- [x] T2 (M): generated book items (kind, group, guard). Verify: test_items "100 books, ids stable".
- [x] T3 (M): weekly pool `book` reward + deterministic book pick + payout. Verify: test_challenges "book reward once", "same book for everyone".
- [x] T4 (L): Abilities view (companion switcher, 4 cards, books list) + sixth view button. Verify: in-game; all six buttons fit.
- [x] T5 (L): teach dialog (choose book, compare, warnings, card flip). Verify: in-game steps.
- [x] T6 (S): skill `guildgames-new-challenge` gets the `book` reward field; `guildgames-new-item` the spellbook kind. Verify: dry run.
- [x] T7 (S): Abilities view and teach modal layouts + overlap test. Verify: test_load "abilities view and teach modal do not overlap"; in-game screenshots per step.

## Review Focus
1. RF1: the same week's task completed on two characters of one account -> one book each (rewards are per character today). Pinned by: T3
2. RF2: a book for an ability retired later -> the book stays (shown greyed "no longer teachable"), never crashes the inventory. Pinned by: T2
3. RF3: teach while the companion is in a running team pick -> refused. Pinned by: T1
4. RF4: a /reload between choosing the book and confirming -> nothing changed, book kept. Pinned by: T5
5. RF5: six view buttons in the 300 px panel -> all fit, tooltips name each view, the arena guide arrow still points at the Arena button. Pinned by: T4
5. RF5: a book of a type-bound ability with no fitting companion yet -> kept in the inventory, teachable once one is caught. Pinned by: T1, T4

## Cross-cutting checklist
- [x] UI layout: `docs/ui-rules.md` (no overlap: layout rects + overlap test per state; icons first, text in tooltips).
- [x] Protocol: none (local items; moves via 091/096).
- [x] Stored data: items (existing), `roster[uid].mv` (096); paid marks reuse challenges.paid.
- [x] 3D models: through `UI/ModelView.lua` (094 T0 preset or `PetView.Portrait`, area `abilities`); guard test passes.
- [x] Trust model: local only.
- [x] Localization: "Tome: {name}", dialog texts.
- [x] Load order: Items before DuelMoves/DuelAbilities (DuelMoves needs Items for battle items), so DuelAbilities
  registers the books into Items (`Items.RegisterBook`) when it loads; `UI\AbilitiesView.lua` after ShopView.
- [x] Packaging: n/a.
- [x] Tests: teach, books, rewards.
- [x] Docs: README, CHANGELOG, doc.md, skills.

## Decisions
- 2026-12-09: user: some weekly tasks give books; ranks give extra AzeCoin ("extra gold for the ranks").
- 2026-12-09: user: each book is named after its ability.
- 2026-12-09: user: any companion can learn any ability. (replaced 2026-12-10, see below)
- 2026-12-09: user: a companion knows only its 4 active moves; a new one replaces one; the UI must make the replacement clear.
- 2026-12-09: user: books can't be given to others.
- 2026-12-09: user: base moves can be replaced too, and nothing comes back.
- 2026-12-10: claude: book tasks and rank bonus as R2 (books only for goal tasks, ranks get coin, not books).
- 2026-12-10: user: the caught type counts: most abilities for everyone, some only for certain types (096 R9: 21 bound,
  all legendaries among them). Book picks (weekly, shop) stay guild-wide and type-blind: a bound book is a reason to
  catch that type, not a dud.

- 2026-12-10: user (menu placement): the moves are managed in a new view "Abilities" next to "Begleiter" (Companion).
- 2026-12-10: user (menu placement): teaching starts only from the companion's ability cards.
- 2026-12-10: user (menu placement): the teach dialog is a modal over the panel.
- 2026-12-10: user: clean UI is a priority: nothing may overlap, not even a little; icons first, text in tooltips (`docs/ui-rules.md`). Ability cards as icons with badges, type icons, compare arrows; learn animation (R8).

- 2026-12-10: user: model views normalized first (094 T0); the Abilities view's companion uses its preset/helper.

- 2026-12-10: claude: step 1 of the teach dialog goes on to step 2 with a click on a book row (no separate Next);
  Back returns to the list. Books are not listed in the Shop until 098 (no "Go to Shop" button yet: the empty list
  says weekly tasks pay them). The R5 warning is one line ("{nick} would have no attack left."); the turn limit
  stays in the doc. The six view tabs are 46 px wide, 49 px apart.
- 2026-12-10: claude: a completed book task also prints "You got Tome: X." in my chat (not the guild line) and its row
  in the Challenges panel shows the book's icon (rarity border, tooltip).

## Open questions
- none (2026-12-10: decided by claude as R2 from the user's "some tasks give books, ranks give extra gold"; the user
  may still change the task list or the +50%)
