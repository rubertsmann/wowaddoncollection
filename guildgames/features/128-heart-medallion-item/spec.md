# 128 Heart Medallion item: spec

- Status: verifying
- Created: 2026-12-15
- Target version: next minor (1.13.0)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A shop item, the Heart Medallion, that gives the shown companion +1 heart when used; 200 AzeCoin, at most 2 bought per day.

## Requirements
- R1: `heartMedallion` is in the shop (group `care`), price 200 AzeCoin, icon + EN/DE name and effect line.
- R2: Using it (Inventory > Use) gives the shown companion exactly +1 heart; the change goes through the same path as
  every heart change (journal line `caught.hearts` with reason `medallion`, `NotePeak`, so TLevel and the board follow).
- R3: Refused, and kept, when there is no shown companion (`none`), the data is read-only (`readonly`) or the hearts are
  at `AzeCaught.MAXIMUM_HEARTS` (`maximum`). A sleeping companion may get a heart (it is not care).
- R4: At most 2 medallions can be **bought** per UTC day (`Wallet.DayOf`, same day as the casino caps). The 3rd purchase
  that day is refused with `daily`; the next day the count starts at 0. Items given as rewards (`Items.Give`, feature
  129) do not count against it and are not limited by it.
- R5: The Shop row shows how many are left today; the Buy button is greyed out at the limit; the refusal has a text.
- R6: The daily counter is stored (`db.caught.bought = { day = <int>, counts = { id = n } }`) and sanitized on load
  (unknown ids, non-integers, negative or above the item's `daily` dropped); a counter from another day counts as 0.
- R7: After a use the published record refreshes (the strongest companion's hearts are in it).

## Non-goals
- No restore-only rule, no per-companion best value (user decision 2026-12-15).
- No limit on using owned medallions; no limit on rewarded ones.
- No new group: it sits with the care items.

## Design
- `Core/Minigames/Items.lua` (changed): catalog entry `{ kind = "heart", hearts = 1, daily = 2 }`; `Items.EFFECTS.heart`;
  `Items.BoughtToday(id, now)` / `Items.DailyLeft(id, now)`; `BuyRefusal(id, myName, now)` gains `daily`; `Buy` counts;
  `SanitizePersisted` cleans `caught.bought`.
- `Core/Minigames/AzeCaught.lua` (changed): `AzeCaught.GiveHearts(delta, reason, uid)` (public wrapper of the local
  `changeHearts`, target = `CareTarget(uid)`), returns `{ before, after }` or nil + reason.
- `UI/ShopView.lua` (changed): refusal texts `daily`, `maximum`; Shop row effect line gets "Left today: n of 2";
  after a heart use fire `CAUGHT_CHANGED` and `Catcher.PublishSoon(false)`.
- `Locales/deDE.lua`, `tests/test_items.lua` (+ guard kind list), `README.md`, `CHANGELOG.md`.
- Data shape change: new optional `db.caught.bought` (additive, sanitized; older versions ignore it).
- Message shape change: none (hearts are already in the published record).
- Pure logic in Items / AzeCaught; no new WoW calls.

## Tasks
- [x] T1 (S): `AzeCaught.GiveHearts`. Verify: test "heart medallion" (+1, journal reason, refusals none/readonly/maximum).
- [x] T2 (M): catalog entry, `EFFECTS.heart`, daily counter in Buy/BuyRefusal, sanitizer. Verify: test "heart medallion
      daily limit" (2 ok, 3rd `daily`, next day ok, reward Give not counted, corrupt `bought` repaired).
- [x] T3 (S): ShopView texts, "left today", publish after use. Verify: test_load shop row + in-game step.
- [x] T4 (S): deDE, README, CHANGELOG; full suite green. Verify: `luajit tests/run.lua`.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: clock across UTC midnight / saved `bought.day` from yesterday -> counts as 0 today. Pinned by: T2
2. RF2: corrupt `caught.bought` (string, negative, huge, unknown id) -> repaired, never blocks buying forever. Pinned by: T2
3. RF3: refused use (no companion, read-only, maximum) -> medallion kept, no journal heart line. Pinned by: T1
4. RF4: reward medallions (Give) at the stack limit / with the daily count reached -> Give unaffected by daily. Pinned by: T2
5. RF5: several active companions -> only the shown one gets the heart. Pinned by: T1

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged; hearts are already published and bounded (+-MAXIMUM_HEARTS).
- [x] Stored data: no `Store.SCHEMA` bump; additive `caught.bought`, sanitized in `Items.SanitizePersisted`.
- [x] Trust model: n/a, local item data only.
- [x] Localization: ids stored; texts via `Text[...]`, deDE added.
- [x] Load order: n/a, no new file.
- [x] Packaging: n/a, no new file.
- [x] UI layout: the "left today" goes into the existing effect line (no new region); no overlap change.
- [x] 3D models: n/a.
- [x] Tests: in `tests/test_items.lua`; adversarial cases RF1-RF5.
- [x] Docs: README item list, CHANGELOG Unreleased, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-15: plain +1 heart, no restore-only rule; 200 AzeCoin; at most 2 bought per day (user).
- 2026-12-15: "200 gold" read as 200 AzeCoin (the shop's currency; every price is whole AzeCoin).
- 2026-12-15: the day is the UTC day of `Wallet.DayOf` (same as the casino caps, the daily boards use the same split).
- 2026-12-15: it targets the shown companion, like care items from the Inventory (several can be active).
- 2026-12-15: group `care`, icon `Interface\Icons\INV_ValentinesCandy` (to be confirmed in game), EN "Heart Medallion",
  DE "Herzmedaillon".

## Open questions
- Does `INV_ValentinesCandy` exist in WoW Forever? Likely: the AZEcaught guild preview already uses it for the hearts badge (UI/AzeCaughtPanel.lua). (needs: game)
