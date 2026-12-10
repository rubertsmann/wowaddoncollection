# 093 Companion duels: team pick of up to six: spec

- Status: done
- Created: 2026-12-09
- Target version: 1.5.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Depends on: 091 T1-T4 (session core and test modes; the network is not needed to build the pick). Used by: 094.

## Goal
After an accepted invite both players pick 1 to 6 companions in fighting order; the fight starts when both confirmed.

## Requirements
- R1: The arena team dialog (`UI/TeamDialog.lua`) gets a duel mode: `slots = 6`, `minimum = 1`, no wager box, no
  win chance, no opponent carousel. The opponent's team stays hidden; only their pick count shows as six dots that fill while
  they pick (091 `cnt`), and "ready" once they confirmed. Their companions are only shown as each one enters the fight.
- R2: Eligible companions are the arena's (owned, in the roster); the same companion only once. Fighting order = pick
  order; clicking a filled slot empties it (`TeamDialog.ClearSlot`). `Arena.Team` needs exactly 3, so the duel uses a
  new `Duel.Team(uids)` (1..`Duel.TEAM_LIMIT` distinct uids of mine -> fighters with `mv`, or nil and `team` /
  `nocompanion`, the Arena.Team reasons). The six slots are two rows of three. Every pick change sends `cnt` (091).
- R3: A 90 s countdown is shown; Confirm sends the team (091 `team`) and locks the slots; "Waiting for <name>..." until
  theirs arrives (their six dots show "ready"); Cancel = `end` with `abort` (no winner); the countdown running out =
  `end` `timeout`, no winner (091 R6).
- R4: The dialog closes when the duel ends for any reason (timeout, left, declined).
- R5: The arena request/accept dialog keeps working exactly as before (3 slots, wager, win chance).
- R6: The dialog is the `local` controller's pick (091 R11): it only calls `session:Submit(side, team)`. In `both`
  mode it opens twice, titled "Team for side A" / "Team for side B"; the opponent's dots show the other side's count.

- R7: Clean UI (`docs/ui-rules.md`). `TeamDialog.Layout(request)` returns every rect for the arena mode (3 slots) and
  the duel mode (6 slots in two rows of 3, the opponent's six dots row, the countdown ring, ✓ and ✗); the hidden
  wager box leaves no gap. "Waiting for <name>..." becomes an hourglass on the dots row (text in its tooltip), "ready"
  a green ✓ on it, side A/B in `both` mode an A/B badge at the title. The overlap test covers 3 and 6 slots, empty
  and full.
## Non-goals
- Saved team presets.

## Design
- Files touched: `UI/TeamDialog.lua` (request fields `mode`, `slots`, `minimum`, `host`, `title`, `sideBadge`,
  `opponentStatus`, `secondsLeft`, `stayOpen`, `onPicks`, `onCancel`, `refusalText`; `TeamDialog.Layout(request)`,
  `Limits`, `Cancel`, `RefreshCountdown`; every part placed from the layout; a second 8-row roster list for the duel
  mode, since the scroll list builds its rows once); new `UI/DuelPick.lua` (its own 300x376 window at the centre,
  in UISpecialFrames; opens on the seat's "pick" prompt, follows DUEL_ACTION/DUEL_CHANGED, Cancel/Escape =
  `Duels.End("abort")`, `both` mode: A then B in the same window); `Core/Minigames/Arena.lua` (`Arena.TeamOf(uids,
  minimum, maximum)`, `Arena.Team` = 3..3); `Core/Minigames/Duel.lua` (`Duel.Team` = 1..TEAM_LIMIT); `UI/DuelDev.lua`
  (header); TOCs; `Locales/deDE.lua`.
- Data shape change: none. Message shape change: none (091 `team`).

## Tasks
- [x] T1 (M): `Duel.Team(uids)` + TeamDialog request options for slot count/minimum, wager and chance optional. Verify: test_duel "team of 1..6" (7 uids, a duplicate, a foreign uid refused); arena dialog unchanged (in-game step 1).
- [x] T2 (S): duel mode wiring to the session states. Verify: `/ggd duel bot` shows the pick, confirm starts the fight; `/ggd duel both` asks for both teams.
- [x] T3 (S): countdown + waiting text + cancel. Verify: in-game steps 2-3.
- [x] T4 (S): `TeamDialog.Layout` + overlap test (3 and 6 slots); hourglass, ✓, A/B badges. Verify: test_load "team dialog does not overlap"; in-game screenshots arena and duel mode.

## Review Focus
1. RF1: a roster of 2 companions -> confirm with 2 works (minimum 1, not 6). Pinned by: T1
2. RF2: a companion released/renamed during the pick -> the team built at confirm time (`Arena.Team(uids)`), a missing uid refuses confirm. Pinned by: T1
3. RF3: the arena's 3-slot request still needs exactly 3. Pinned by: T1

## Cross-cutting checklist
- [x] UI layout: `docs/ui-rules.md` (no overlap: layout rects + overlap test per state; icons first, text in tooltips).
- [x] Protocol: none. - [x] Stored data: none. - [x] Trust model: own data only.
- [x] Localization: new texts (deDE). - [x] Load order: unchanged. - [x] Packaging: n/a.
- [x] Tests: test_duel "team of 1..6", test_load layouts + pick flow. - [ ] Docs: doc.md done; README/CHANGELOG with 094.

## Decisions
- 2026-12-09: reuse the arena TeamDialog (one team picker in the addon) instead of a second dialog.

- 2026-12-09: user (UI questions): the opponent's team: only the count while picking; each companion shown when it enters the fight.
- 2026-12-10: `Duel.Team` instead of `Arena.Team` (that one needs exactly 3); pick order = fighting order; six slots in
  two rows; pick timeout ends without a winner.
- 2026-12-10: user: clean UI is a priority: nothing may overlap, not even a little; icons first, text in tooltips (`docs/ui-rules.md`). Team pick: hourglass/✓/A-B badges, layout test for 3 and 6 slots (R7).

- 2026-12-10: the dialog stays one (TeamDialog); a duel's pick re-parents it into its own window (`UI/DuelPick.lua`),
  since the arena view may be closed. A duel pick closes an open arena request; an arena request does not open while
  a duel pick shows.
- 2026-12-10: `both` mode asks side A, then side B in the same window (one dialog), not two windows at once.
- 2026-12-10: the pick starts with the first six of the roster (the active one first) and sends that count at once.
- 2026-12-10: arena mode moved a few pixels so nothing touches (chance/error lines under the list, ✓/✗/wager 6 px from
  the bottom); VS keeps its place on the gap between the cards' arrows (its own layer, tested against the arrows).

## Open questions
- none
