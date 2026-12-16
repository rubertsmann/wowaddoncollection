# 135 Profession buttons below the recipe table: spec

- Status: done
- Created: 2026-12-16
- Target version: 2.11.0 (UI only)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
My profession buttons (the quick "open and sync this profession" icons) and their "CLICK HERE" hint move from the
right end of the Recipes filter row to a footer row below the recipe table, next to the sync status light, a bit
smaller.

## Requirements
- R1: The Recipes tab has a footer row under the recipe table (left of the detail panel); the table ends above it.
- R2: The sync status light (`UI/SyncStatusButton.lua`, now next to the window title) moves into this footer at its
  left end; tooltip, click (Debug tab) and shift-click (`/ps comm`) unchanged; `ui.hideSyncButton` still hides it and
  the profession buttons then start at the footer's left end.
- R3: The profession buttons (`createProfessionButton`, up to `PROFESSION_ICONS.maximum` = 5) sit in the footer to the
  right of the light, left to right in `Model.OwnProfessions` order, size 20 px instead of 24 (recipe count text still
  readable), gap 4 px; tooltip, secure open action, combat deferral and click logging unchanged.
- R4: The pulsing "CLICK HERE" hint points at the buttons from their right side in the footer ("<- CLICK HERE")
  while every profession is at 0, and never covers the table or the detail panel.
- R5: The filter bar no longer reserves space for profession icons (`FilterBarLayout` without `iconCount`), so 136
  can use the full row.
- R6: Nothing overlaps at the minimum window size with 5 profession buttons and the light (layout test).

## Non-goals
- No change to what a profession button does (Model.OpenAction) or to the sync light's colours.
- No footer content on the other tabs beyond the sync light (see open question).

## Design
- Files touched:
  - `Core/View/RecipeTable.lua` (changed): `FOOTER = { bottom 8, height 20, gap 6, right 24, light 16, lightGap 8,
    hintGap 10 }`, `PROFESSION_ICONS.size` 24 -> 20, `TabBottomInset()` (34), pure `FooterLayout(iconCount,
    lightShown)` -> rects light, icon1..n (leftmost first), hint; `FilterBarLayout()` without the icon part.
  - `UI/Window.lua` (changed): a footer frame along the window's bottom edge (every tab ends `TabBottomInset()` above
    the bottom); the light at its left end; a plain `professionSlot` frame that `UI.LayoutFooter()` places from
    `FooterLayout` (right of the light, or at the left end when it is hidden); profession buttons (parent Recipes tab,
    so they hide with it) anchor left to right from the slot through SecureDock, 20 px; the hint anchors to the right
    of the rightmost button; the maintainer's builds button moves to the footer's right end (clear of the resize grip).
  - `UI/SyncStatusButton.lua` (changed): `Attach(parent)`, the caller places it; `SetShown` calls `UI.LayoutFooter`;
    tooltip opens above (it sits at the bottom now).
  - `tests/test_recipe_footer.lua` (new), `tests/test_recipe_table.lua` (filter bar test without icons).
- Data shape change: none. Message shape change: none.

## Tasks
- [x] T1 (S): pure `FooterLayout` + test, `FilterBarLayout` without icons (update its test). Verify: offline.
- [x] T2 (M): footer row: recipe list shortened, light moved, profession buttons re-anchored through SecureDock at 20 px.
  Verify: in game, open each profession from the footer, in and out of combat.
- [x] T3 (S): scan hint in the footer. Verify: fresh character (all 0) shows "<- CLICK HERE" in the footer.
- [x] T4 (S): docs. Verify: README/CHANGELOG/doc.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Buttons are secure frames: re-anchoring in combat is forbidden -> SecureDock place function only out of combat;
   opening the window in combat shows them after combat (as today). Pinned by: T2.
2. RF2: `ui.hideSyncButton` on -> no gap where the light was. Pinned by: T1.
3. RF3: Character with 0 professions -> empty footer, light only, no hint. Pinned by: T1, T3.
4. RF4: Recipe count "123" on a 20 px icon -> still fits (font check, or move the count below/beside). Pinned by: T2.
5. RF5: Footer height + table at the minimum window height -> at least a few table rows stay visible. Pinned by: T1.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged.
- [x] Stored data: unchanged (`ui.hideSyncButton` reused).
- [x] Trust model: n/a.
- [x] Localization: "<- CLICK HERE" string variant added to enUS/deDE.
- [x] Load order: unchanged (no new file).
- [x] Packaging: unchanged.
- [x] UI layout: `FooterLayout` rectangles + overlap test; icons with tooltips (already).
- [x] 3D models: n/a.
- [x] Tests: footer layout test, filter bar layout test updated.
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: "talent sync buttons and its marker" = my profession buttons (open the profession so it is read and
  synced) and the pulsing "CLICK HERE" hint (assumption, see open question).
- 2026-12-16: The sync light moves from the title to the Recipes footer, so the buttons can sit "right next to" it
  (assumption: today the light is next to the title, not below the table; see open question).

- 2026-12-16: User confirmed both assumptions; the sync light goes to the window's bottom-left corner on every tab, the
  profession buttons beside it on the Recipes tab only.

- 2026-12-16: The footer spans the whole window (all tabs end 22 px higher) instead of only the Recipes tab: the light
  sits bottom-left on every tab without overlapping any tab's content. Toggling the light moves the plain slot frame,
  never a secure button.

## Open questions
- none
