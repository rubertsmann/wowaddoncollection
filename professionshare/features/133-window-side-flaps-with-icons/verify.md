# 133 Window side flaps with icons: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 647 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 650 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | tabs as flaps, order, hidden tab leaves no gap | layout: `test_side_tabs` "a hidden tab leaves no gap..."; look: in-game step 1, 3 | OFFLINE (layout) / NOT-VERIFIED (look) | 650 passed | layout pass | 2026-12-16 |
| R2 | tooltip + checked state | in-game step 2 | NOT-VERIFIED | | | |
| R3 | Orders count as badge, hideNumber | in-game step 4 | NOT-VERIFIED | | | |
| R4 | Options gear below a gap, slot for change log | `test_side_tabs` "every tab count with Options and the change log fits"; in-game step 5 | OFFLINE (layout) / NOT-VERIFIED (click) | 650 passed | layout pass | 2026-12-16 |
| R5 | text row gone, content moved up | in-game step 6 | NOT-VERIFIED | | | |
| R6 | no overlap, UI scales | `test_side_tabs` (2 px apart, inside the minimum height); in-game step 7 | OFFLINE (layout) / NOT-VERIFIED (scale) | 650 passed | | |
| R7 | SelectTab, minimap opens Orders, /ps debug | in-game step 3, 8 | NOT-VERIFIED | | | |
| R8 | hammer minimap icon, news letter unchanged | in-game step 8 | NOT-VERIFIED | | | |
| RF1 | Feedback flap appears/vanishes with the roster | layout test (no gap); live update in game | OFFLINE (layout) / NOT-VERIFIED | | | |
| RF2 | 3-digit badge fits | in-game step 4 (reads "99+" above 99, `SideTabs.SetBadge`) | READ-ONLY | `UI/SideTabs.lua` SetBadge | | |
| RF3 | minimum height fits all flaps | `test_side_tabs` at `MINIMUM_HEIGHT` 520 | OFFLINE | 650 passed | pass | 2026-12-16 |
| RF4 | window at the right screen edge keeps flaps on screen | in-game step 7 (`SetClampRectInsets(0, 34, 0, 0)`) | NOT-VERIFIED | | | |
| RF5 | mailbox side tabs unchanged after the helper port | in-game step 9 | NOT-VERIFIED | | | |

## In-game checklist (things only the user can do)
Deployed to the dev copy (`ProfessionShare-Dev`); **TOC changed (new `UI/SideTabs.lua`): restart the game**, `/reload` is not enough. Open with `/psd`.
- [ ] 1. Flaps on the window's right edge, top to bottom: Recipes (scroll), Orders (crate), Mail (letter), Misc Items (bag), Feedback (note, dev build always), Debug (wrench, dev build); then a gap; then the gear.
- [ ] 2. Hover each flap: name + one line; the current tab's flap glows, clicking another switches tab and glow.
- [ ] 3. `/psd debug` opens on the Debug flap.
- [ ] 4. With unseen orders: red number on the Orders flap (old text "Orders (n)" gone); Options > badge number off: no number.
- [ ] 5. Gear opens the options; it does not stay highlighted.
- [ ] 6. No tab row at the top any more; every tab's top controls (Recipes bar, Orders filter, Misc mode + search hint, Mail, Feedback, Debug) sit below the title without touching it or the "Recipe drops" button.
- [ ] 7. Drag the window to the right screen edge: the flaps stay on screen. UI scale 1.0 and the smallest scale: nothing overlaps. German client: tooltips German.
- [ ] 8. Minimap button shows a hammer; with something unseen the letter icon shows; click opens the window.
- [ ] 9. At a mailbox with order mails and lockboxes both on: the mailbox panel's side tabs look and work as before.

## Accepted gaps
- none yet

## Sign-off
The user looked at 133-137 together in game on 2026-12-16 ("looks good and better") and released them in 2.11.0. Rows still marked NOT-VERIFIED or READ-ONLY above were not checked one by one; the user accepted them with that sign-off.
