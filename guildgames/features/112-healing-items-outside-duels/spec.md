# 112 Healing items outside duels: spec

- Status: done
- Created: 2026-12-11
- Target version: 1.6.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Depends on: 108 (wounds)

## Goal
The two existing duel items, Healing Draught and Smelling Salts, also work outside a duel. The Abilities view uses them from a new "Healing" page next to the spellbooks.

## Requirements
- R1: Outside a duel, a **Healing Draught** (`healingDraught`, 20 AzeCoin, unchanged) heals the chosen companion by 35% of its maximum, up to full. It is refused at full health and on a fainted companion, which needs salts.
- R2: Outside a duel, **Smelling Salts** (`smellingSalts`, 40 AzeCoin, unchanged) revive a fainted companion to 25%. They are refused on a companion that is not fainted.
- R3: Inside a duel both items work exactly as today.
- R4: The shop texts say both uses, e.g. "In a companion duel: …; outside: heals the shown companion by 35%". The prices and the shop group stay.
- R5: Abilities view: two small tabs, "Books" and "Healing", over the bottom list (where the spellbooks are now) switch the list. The Healing page lists the two items:
  - icon, name, count and the effect in short;
  - a click uses the item on the companion the view shows;
  - a greyed row with a tooltip reason when the item can't be used (none owned, full health, not fainted, or a duel is running).
  The chosen tab is remembered for the session.
- R6: Using an item gives:
  - the bar update from 108;
  - a short particle effect on the portrait;
  - a sound;
  - a journal line.
  An item is used up only when it heals.
- R7: Refused during a running duel, which has its own item use.
- R8: Offline tests: the use rules (heal, cap, refusals, revive), the item counts, and the Abilities view layout with both tabs and every row state.

## Non-goals
- New items, or changed prices (the user chose to reuse the duel items at their prices).
- Using items from other views. The tooltip can tell where to heal; the Abilities view is the one place to use them.

## Design
- `Core/Minigames/Items.lua`:
  - the two catalog entries get `wound = "heal"` / `"revive"`;
  - `Items.WoundRefusal(id, companion, busy)` returns the reason or nil (the rows' greying uses it too);
  - `Items.WoundItems()` lists the items with `wound`;
  - `Items.UseOnCompanion(id, companion, busy)` returns `ok, result|reason` through `Items.Use` (count, removal, read-only); `Items.EFFECTS.battle` heals with `context.companion` when not in a duel, with the duel's shares (`DuelMoves.HEALING_DRAUGHT_SHARE`, `SMELLING_SALTS_SHARE`), and journals `wounds.item`;
  - the effect texts are extended (locale, deDE).
- `UI/AbilitiesView.lua`:
  - `Layout(options)` gets `options.tab` ("books" | "healing") and `options.heals`; the tabs `booksTab`, `healingTab` (icon + name, layer `tab`) sit where the books header was, the header ("Your spellbooks (n)") moves right of them;
  - the Healing rows `heal1..` (layer `healRow`) use the book row geometry, with a hint line below; the view keeps 300x376;
  - `AbilitiesView.SelectTab`, `HealRows`, `HealRefusalText`, `UseHealing`; `state.tab` is kept for the session;
  - overlap tests for both tabs.
- Data shape change: none (inventory counts exist). Message shape change: none.

## Tasks
- [x] T1 (S): `Items.UseOnCompanion` with the rules R1, R2, R6 and R7. Verify: `tests/test_wounds.lua` or test_items cases.
- [x] T2 (M): the Abilities view tabs, Healing rows, click, greyed reasons and tooltip. Verify: test_load layout for both tabs and use from the view.
- [x] T3 (S): the particle effect and sound on use; the journal line. Verify: test_load.
- [x] T4 (S): shop texts, locale (deDE), README, CHANGELOG, doc.md. Verify: the locale test.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a click at full health, or salts on a healthy companion. Refused, and the item is kept. Pinned by: T1.
2. RF2: an item used while a duel starts at the same moment. Refused through `Duels.Busy()`. Pinned by: T1.
3. RF3: switching companions with the arrows while the Healing page is open. The rows re-evaluate for the shown companion. Pinned by: T2.
4. RF4: the Books page still teaches as before (the teach dialog and its rows are unchanged). Pinned by: T2 (existing tests stay green).

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged.
- [x] Stored data: inventory counts and `hpPct` (108); no schema change.
- [x] Trust model: n/a.
- [x] Localization: tab names, reasons and effect texts through the locale (deDE).
- [x] Load order: unchanged (existing files).
- [x] Packaging: n/a.
- [x] UI layout: tabs and rows in `AbilitiesView.Layout`, overlap tests for both tabs.
- [x] 3D models: n/a.
- [x] Tests: use rules plus layout.
- [x] Docs: README, CHANGELOG, doc.md, the skill `guildgames-new-item` (an item usable outside duels).

## Decisions (user answers and design choices, newest last)
- 2026-12-11 (user): no new items. Healing Draught and Smelling Salts also work outside duels, at their duel prices (20 and 40 AzeCoin) in the existing shop.
- 2026-12-11 (user): the Abilities view gets a "Books / Healing" toggle over its bottom list.

## Open questions
- none
