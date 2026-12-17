# 147 Challenge task text fits its row: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 711 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 713 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Task name one line in its box (FitText 0.8, then "..."), never into the bar; full name and description in the tooltip | test_challenges_ui "every text of a task row and the card keeps to its box ..." (name fitted at 0.8, box = rect width, tooltip has name and description); the look: in-game shots EN/DE | OFFLINE (look NOT-VERIFIED) | 713 passed, 0 failed | pass; shots open | 2026-12-16 |
| R2 | Reward, progress text, check, circle Start and book each in their own rect, none over another or the bar | test_challenges_ui "the panel layout has no overlapping parts ..." (row parts apart by 2 px and inside their row, the progress text on its bar) | OFFLINE | 713 passed, 0 failed | pass | 2026-12-16 |
| R3 | Active card: name, description (2 lines), status, Start and rewards in their rects; the status not under Start | layout test (card parts apart and inside the card); fitted name, status and rewards; description `SetMaxLines(2)` | OFFLINE (2-line cut NOT-VERIFIED) | 713 passed, 0 failed | pass; in game open | 2026-12-16 |
| R4 | Pure `ChallengesView.Layout` + overlap test: longest deDE name, every reward kind, circle row, every status text | layout test over 1 to every row, every slot (book and circle Start) always laid out; the text cases fit through FitText at run time, so the longest deDE name and the status texts are an in-game check | OFFLINE (text cases NOT-VERIFIED) | 713 passed, 0 failed | pass; text cases in game | 2026-12-16 |
| RF1 | longest German name at the smallest UI scale | FitText shrinks to 0.8, then "..."; tooltip full (test); the look in game | NOT-VERIFIED | | open | 2026-12-16 |
| RF2 | a large progress text fits the bar | progress text fitted in a 166 px box on the bar (test); the look in game | OFFLINE (look NOT-VERIFIED) | 713 passed, 0 failed | pass; look open | 2026-12-16 |
| RF3 | circle row with Start + book icon + reward at once | layout test: check, book and Start have fixed, separate slots in every row | OFFLINE | 713 passed, 0 failed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] English client, UI scale 1.0 and the smallest scale: the Challenges panel of this week; `/ggd ch circle` (circle
  row with its Start); a book task (book icon next to the check slot): no text over the bar or another text. Shot to
  evidence/.
- [ ] German client: the longest task names (`/ggd ch add zones6`, `/ggd ch add upkill5`, `/ggd ch add closecall5`)
  shrink or end in "..."; hover shows the full name and description. Shot to evidence/.
- [ ] Active card: grouped ("Leave your group ..."), running, after the run: the status stays on one line above Start;
  the description is at most 2 lines. Shot to evidence/.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
