# 157 Heart Locket trinket: spec

- Status: verifying
- Created: 2026-12-16
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Heart Locket (Herzmedaillon-Anhänger, 900 AzeCoin): a trinket that blocks the first heart each companion would lose to neglect per day.

## Requirements
- R1: Catalog entry `heartLocket`, group `trinkets`, kind `trinket`, `trinket = "heartGuard"`, `stack = 1`, price `900 * COIN`, name "Heart Locket" / deDE, effect "Worn: the first heart each companion would lose to neglect each day is kept." / deDE.
- R2: In `loseHeartsToNeglect` (`Core/Minigames/AzeCaught.lua:2077`): while worn, the first loss of a companion in a UTC day is blocked; later losses that day go through.
- R3: A blocked loss is written to the heart history (reason `locket`, delta 0 or a marked row) so the player sees the locket worked.
- R4: The per-companion day mark is stored (`companion.locketDay`, a UTC day number) and sanitised on load.
- R5: Hearts gained (medallion, care) are not touched.

## Non-goals
- No protection against hearts lost from other reasons than neglect (if any exist).
- No retroactive refunds.

## Design
- `Core/Minigames/AzeCaught.lua` (changed): the guard in `loseHeartsToNeglect`; sanitiser line for `locketDay`.
- `Core/View/Model.lua` (changed): heart history row text for `locket`.
- Items catalog, deDE, README, CHANGELOG.
- Icon: `Interface\Icons\INV_Jewelry_Necklace_..` (needs a check in game)
- Data shape change: new optional companion field `locketDay` (integer); additive, sanitised; no schema bump (decide in T1)
- Message shape change: none (the guild sees hearts only through the published strongest companion, unchanged)
- Pure logic lives in: `AzeCaught` heart code; WoW calls only in `Core/Game/Api.lua`.
- Steps follow the `guildgames-new-item` skill (catalog, effect, deDE, test, README/CHANGELOG, `luajit tests/run.lua`, deploy).

## Tasks
- [x] T1 (S): Decide: schema bump or additive optional field (record). Verify: Decision line
- [x] T2 (M): Guard in `loseHeartsToNeglect` + `locketDay` + sanitiser. Verify: `tests/test_hearts.lua` (or the hearts suite): first loss blocked, second goes, next day blocked again, without locket all go
- [x] T3 (S): History row `locket`. Verify: `Model.HeartHistory` test
- [x] T4 (S): Catalog entry + deDE. Verify: catalog guard, locale test
- [x] T5 (S): README + CHANGELOG. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Loss of 2 hearts in one tick (long offline neglect): only one is blocked. Pinned by: T2
2. RF2: Garbage `locketDay` in SavedVariables (string, huge) -> dropped on load. Pinned by: T2
3. RF3: Day boundary in UTC, not local time, so the result matches the weekly tasks. Pinned by: T2

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged
- [x] Stored data: additive optional field `locketDay` on a companion, sanitised; decision in T1
- [x] Trust model: n/a, items are local and nothing is sent to the guild
- [x] Localization: name and effect as `Text["..."]`, keys in `Locales/deDE.lua`; chat lines through `Text`
- [x] Load order: n/a, no new file
- [x] Packaging: n/a, no new file
- [x] UI layout: heart history row fits its row (existing layout); trinket slot icon
- [x] 3D models: n/a
- [x] Tests: hearts suite (block, second loss, next day, no locket, garbage), catalog guard
- [x] Docs: README item list, CHANGELOG `## Unreleased`, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-16: one feature per item from the 11-item plan (user asked to create a feature for each); prices and effects as planned in that conversation.
- 2026-12-16: 900 > 2 medallions per day at 200: it saves at most one heart per companion per day, with 6 companions up to 6.
- 2026-12-17: Built with 150-160 in one go (user, 2026-12-17).
- 2026-12-17: T1: additive optional companion field `locketDay`, sanitised (SafeInteger); no schema bump.
- 2026-12-17: German name: "Herzamulett" (the spec's own suggestion; "Herzmedaillon-Anhänger" is too close to the Heart Medallion). Price kept at 900. Both open questions answered by the default; the user can change them.
- 2026-12-17: The kept heart is a ledger row with delta 0 and reason `heartLocket`; `CleanHeartLedger` keeps delta 0 only for that reason.
- 2026-12-17: DEVIATION: R3: no own history text: the row shows the item name ("Heart Locket") with change 0, like every item row.

## Open questions
- Name in German: "Herzmedaillon-Anhänger" is close to "Heart Medallion" (Herzmedaillon): pick another, e.g. "Herzamulett"? (needs: user)
- Price with 6 companions: 900 may be cheap; keep? (needs: user)
