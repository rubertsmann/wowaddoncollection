# 130 Hearts history: verification

Levels: `OFFLINE` | `IN-GAME` | `MULTI-CLIENT` | `READ-ONLY` | `NOT-VERIFIED`.

Baseline before work: `luajit tests/run.lua` -> 676 passed, 0 failed (after 129)
Result after work:    `luajit tests/run.lua` -> 681 passed, 0 failed

| ID | Requirement / Review Focus | How verified | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | care and medallion booked with t/d/r/a; neglect merged; gap starts a new line | test_heart_history "a medallion and a care action...", "neglect losses in a row..." | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |
| R2 | opens, toggles, unknown uid closes; panel button exists | test_load "all TOC files run in order..." (heart history block) | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |
| R2 | click on the panel heart and the pet view heart in the real client, window looks right | in-game steps 1-3 | NOT-VERIFIED | needs user | | |
| R3 | empty text | in-game step 1 (a companion without changes) | NOT-VERIFIED | needs user | | |
| R4 | sanitizer, not published | "a corrupt ledger is repaired entry by entry..." | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |
| R5 | independent of the journal | own field `companion.hl` | READ-ONLY | Core/Minigames/AzeCaught.lua bookHearts | | |
| RF1-RF3 | merge, repair, cap | test_heart_history | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |
| RF4 | list + note fit | "the window's columns sit side by side..." (failed at 13 rows: `680 passed, 1 failed`) | OFFLINE | 681 passed, 0 failed | pass | 2026-12-15 |

## In-game checklist (things only the user can do)
Deployed 2026-12-15 09:20; **restart the game** (new file in the TOC).
- [ ] 1. AZEcaught panel: hover the hearts (tooltip "Click: heart history"), click: a window "<name>  <n>"
      opens, "No heart changes yet." for a companion without changes since the update.
- [ ] 2. Care for a needy companion (or use a Heart Medallion): a row "just now | Fed | +1 | <n>" appears at the top.
- [ ] 3. Pet view (minimap mode): click the corner heart: the same window for that companion; click again: it closes.
      Drag the window by its body: it moves.

## Accepted gaps
- none
