# 159 Mystery Tome item: spec

- Status: verifying
- Created: 2026-12-16
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Mystery Tome (Geheimnisvoller Foliant, 200 AzeCoin): a new item kind `bookBox` that turns into a random spellbook (75% common, 20% rare, 5% epic) when used.

## Requirements
- R1: Catalog entry `mysteryTome`, group `spellbooks`, listed in the Shop (not `unlisted`), new kind `bookBox`, price `200 * COIN`, name "Mystery Tome" / "Geheimnisvoller Foliant", effect "Use: becomes a random spellbook (75% common, 20% rare, 5% epic)." / deDE.
- R2: `Items.EFFECTS.bookBox` rolls the rarity by the weights, then a random non-boss, non-retired ability of that rarity (`DuelAbilities` list), and gives its book with `Items.Give(bookID, "mysteryTome")`.
- R3: The result shows: chat line with the book's name in its rarity colour and the existing rarity sparkles on the Use button.
- R4: Boss books and legendaries are never rolled.
- R5: Expected value stays below the price: 0.75*100 + 0.2*300 + 0.05*800 = 175 < 200 (a test pins the weights).
- R6: The random roll is local (`math.random`); nothing is sent.

## Non-goals
- No pity counter or duplicate protection.
- Not sold in the book shop's daily slots.

## Design
- `Core/Minigames/Items.lua` (changed): catalog entry, `EFFECTS.bookBox`, `MYSTERY_WEIGHTS`.
- `Core/Minigames/DuelAbilities.lua` (read): the per-rarity list (the one the book shop uses, `entry.rarity == rarity and not retired and not boss`).
- `UI/ShopView.lua` (changed): Use button for `bookBox`; sparkles.
- `tests/test_items.lua` / `tests/test_spellbooks.lua` (changed): guard kind list, roll tests.
- deDE, README, CHANGELOG.
- Icon: `Interface\Icons\INV_Misc_Book_09` (check in game)
- Data shape change: none (the rolled book is a normal book id)
- Message shape change: none
- Pure logic lives in: `Items`, `DuelAbilities`; WoW calls only in `Core/Game/Api.lua`.
- Steps follow the `guildgames-new-item` skill (catalog, effect, deDE, test, README/CHANGELOG, `luajit tests/run.lua`, deploy).

## Tasks
- [x] T1 (M): `EFFECTS.bookBox` with an injectable random for tests. Verify: `test_spellbooks.lua`: roll 0.1 -> common, 0.8 -> rare, 0.97 -> epic, never boss/legendary, count +1
- [x] T2 (S): Weights test: expected value < price. Verify: `test_items.lua`
- [x] T3 (S): Shop Use for `bookBox`, chat line, sparkles. Verify: test_load Shop part; in game
- [x] T4 (S): Catalog entry + deDE + guard kind. Verify: catalog guard, locale test
- [x] T5 (S): README + CHANGELOG. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: The book stack is full (if books have a stack) -> refused before rolling, tome kept. Pinned by: T1
2. RF2: A rarity list that is empty (all retired) -> fall back to common, never an error. Pinned by: T1
3. RF3: Book group shows the tome among unlisted books without a teach button confusion. Pinned by: T3

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged
- [x] Stored data: no schema change
- [x] Trust model: n/a, items are local and nothing is sent to the guild
- [x] Localization: name and effect as `Text["..."]`, keys in `Locales/deDE.lua`; chat lines through `Text`
- [x] Load order: n/a, no new file
- [x] Packaging: n/a, no new file
- [x] UI layout: the tome row in the Shop's spellbook group; Use button, no teach button
- [x] 3D models: n/a
- [x] Tests: `test_spellbooks.lua` (rolls, no boss/legendary, empty list), weights test, guard kind list
- [x] Docs: README item list, CHANGELOG `## Unreleased`, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-16: one feature per item from the 11-item plan (user asked to create a feature for each); prices and effects as planned in that conversation.
- 2026-12-16: No legendary in the roll: legendaries are 2000 in the shop and would make the tome a lottery ticket.
- 2026-12-17: Built with 150-160 in one go (user, 2026-12-17).
- 2026-12-17: No daily limit (default).
- 2026-12-17: DEVIATION: R3: no rarity sparkles on the Use button (the inventory row has none to reuse); the chat and status lines carry the colour.

## Open questions
- Daily buy limit (like the medallion)? Default none. (needs: user)
