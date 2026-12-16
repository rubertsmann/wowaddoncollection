# 133 Window side flaps with icons: spec

- Status: done
- Created: 2026-12-16
- Target version: 2.11.0 (UI only)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The main window's text tab buttons and the text **Options** button become icon flaps on the window's right edge, like
the talent/spellbook side tabs, so the top row is free.

## Requirements
- R1: Every tab of `tabDefinitions()` (Recipes, Orders, Mail, Misc Items, Feedback, Debug) is a square icon flap on
  the right outer edge of the main window, top to bottom in `tabDefinitions()` order; a hidden tab (Debug before
  `/ps debug`, Feedback without the reader in the roster) leaves no gap.
- R2: Each flap has a tooltip with the tab name (title) and one line on what the tab holds; the selected flap is
  highlighted (checked state), the others are not.
- R3: The Orders notice (count badge / icon of `UI.SetNotice`) shows on the Orders flap as a number badge instead of
  the button label text; `hideNumber` shows the icon only.
- R4: **Options** is a gear icon flap, below the tab flaps with a visible gap (it opens the options, it is not a tab);
  tooltip "Options". The flap column also reserves the slot directly below the gear for the change log flap of 134.
- R5: The text tab row (`TOPLEFT 12,-30`) and the Options button are gone; the tab content frames (`createTabFrame`,
  debug tab) start right below the title, gaining the freed row height.
- R6: The flaps move with the window, stay clickable at UI scale 1.0 and the smallest allowed scale, and never
  overlap each other, the resize grip, the drops button or the member builds button.
- R8: The minimap button shows a hammer icon (`INV_Hammer_20`) instead of the note; the news letter while something
  is unseen is unchanged. The TOC `IconTexture` (addon list) stays as is.
- R7: `UI.SelectTab`, the minimap button / slash commands that open a given tab, and the Debug unlock keep working.

## Non-goals
- No new tabs, no tab content changes; the mailbox side tabs (`UI/MailTabs.lua`) look the same.
- The change log window itself (feature 134).

## Design
- Files touched:
  - `UI/SideTabs.lua` (new): one side-tab helper (create a flap: size, icon, tooltip, checked state, badge; lay out a
    column on a parent's right edge). `UI/MailTabs.lua` (changed) is moved onto it, so there is one helper per job.
  - `Core/View/RecipeTable.lua` (changed, pure): `SIDE_TABS` + `SideTabLayout(tabKeys, actionKeys)` -> rectangles for every flap (tabs, gap, Options, change-log slot) in window coordinates.
  - `UI/Window.lua` (changed): `tabDefinitions()` gets `icon` + `tooltip` per tab; `layoutTabButtons` places flaps
    from the layout; `selectTab` sets the checked state; `UI.SetNotice` puts the count on the Orders flap badge;
    Options button replaced; `createTabFrame` / debug tab top offset -58 -> `TAB_CONTENT_TOP` 36 (not 30: the
    search hints above the filter bars need room below the title); `SetClampRectInsets` includes the flaps.
  - `ProfessionShare.toc`, `ProfessionShare-Dev.toc` (changed): `UI/SideTabs.lua` before `UI/MailTabs.lua` and
    `UI/Window.lua` (after `UI/SyncStatusButton.lua`).
  - `Locales/*.lua`: tooltip lines per tab.
- Icons (client textures, checked in game at the QA run): Recipes `INV_Scroll_03`, Orders `INV_Crate_01`, Mail `INV_Letter_18`, Misc Items `INV_Misc_Bag_10`, Feedback `INV_Misc_Note_01`, Debug
  `Trade_Engineering`, Options `INV_Misc_Gear_01`.
- Data shape change: none. Message shape change: none.
- Pure logic lives in: the layout function; WoW calls only in `Core/Game/Api.lua` / UI.

## Tasks
- [x] T1 (M): `UI/SideTabs.lua` helper; port `UI/MailTabs.lua` onto it unchanged in look. Verify: offline load test
  + mailbox side tabs in game unchanged.
- [x] T2 (S): pure `SideTabLayout` + test (every count 4..6 tabs, gap before Options, change-log slot, no overlap, inside
  the window height at minimum window height). Verify: `tests/test_side_tabs.lua`.
- [x] T3 (M): Window: flaps replace tab buttons and Options; selected state; notice badge on Orders. Verify: in game,
  every tab, `/ps debug` adds Debug, badge count.
- [x] T4 (S): content frames move up (-58 -> -36); check every tab's top row for overlap with the title / drops
  button. Verify: screenshot per tab.
- [x] T6 (S): minimap `DEFAULT_ICON` -> hammer. Verify: in game, minimap button and news letter.
- [x] T5 (S): locales (enUS/deDE + the other shipped locales fall back), README/CHANGELOG/doc.md. Verify: locale test.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Feedback tab appears/disappears on a roster update while the window is open -> flaps re-laid out, no gap,
   the selected tab falls back to Recipes if it vanished. Pinned by: T2, T3.
2. RF2: Notice count 3 digits / hideNumber -> badge fits on the flap, does not cover the icon centre. Pinned by: T3.
3. RF3: Window at its minimum height -> all flaps + gear + change-log slot still fit beside the window. Pinned by: T2.
4. RF4: Window dragged to the right screen edge -> flaps are outside the frame; `SetClampedToScreen` must include them
   (clamp insets) or they get cut off. Pinned by: T3.
5. RF5: Mailbox side tabs after the helper port look and behave as before (099 options). Pinned by: T1.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (UI only).
- [x] Stored data: unchanged; no new setting.
- [x] Trust model: n/a, no peer text shown in the flaps.
- [x] Localization: tooltip strings through `addon.Text`, deDE added.
- [x] Load order: `UI/SideTabs.lua` before `UI/MailTabs.lua` in both TOCs.
- [x] Packaging: new file under `UI/` is shipped by the existing `ship` rule; check the built zip.
- [x] UI layout: pure layout rectangles + overlap test (T2); icons with tooltips.
- [x] 3D models: n/a.
- [x] Tests: `tests/test_side_tabs.lua` (layout, hidden tabs, minimum height).
- [x] Docs: README (window description), CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: Split from one user request into 133 (flaps), 134 (change log), 135 (profession buttons footer), 136
  (filter bar), 137 (request icon). Build order 133 -> 134 -> 135 -> 136 -> 137, stop after each for the user's QA
  run (each frees space the next one uses: 133 frees the top row, 135 the right end of the filter bar).
- 2026-12-16: Options and the change log are action flaps in the same column, below the tabs with a gap, so they read
  as "not a tab" (user: "change all tabs and options button to flaps on the right side ... using icons").
- 2026-12-16: The mailbox side tabs move onto the same helper (one helper per job), look unchanged.

- 2026-12-16: User: icons as proposed; minimap button becomes a hammer icon (added here as R8/T6).

## Open questions
- none
