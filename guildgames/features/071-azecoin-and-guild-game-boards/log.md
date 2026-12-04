# 071 AzeCoin and guild game boards: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-04 07:01 | PLAN | Feature created
- Did: scaffolded `features/071-azecoin-and-guild-game-boards/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-04 07:01 | DECISION | 10 questions answered, spec filled
- Did: asked 10 design questions (game mapping, Coin/Lever score, daily limit, periods, per-play pay, migration, effort, income gap, TLevel/unit); wrote spec.md R1-R10, economy table, T1-T10, review focus.
- Result: plan ready; 3 open questions (conversion rate vs x0.25 prices, per-game wager cap size, reward amounts).
- Evidence: spec.md "Decisions" and "Open questions".
- Next: user answers OQ1-OQ3, then T1 (Wallet in AzeCoin).

## 2026-12-04 07:10 | DECISION | open questions closed, Arena lower-stake rule added
- Did: recorded OQ1 (1 gold = 1 AzeCoin), OQ2 (keep 500/game/day wager cap), OQ3 (rewards accepted); added R11 + T11 + RF6 (arena wagers meet at min(A, B), challenger refunded the difference).
- Result: spec complete, no open questions.
- Evidence: spec.md "Decisions".
- Next: T1 Wallet in AzeCoin with per-game daily cap.

## 2026-12-04 07:38 | BUILD | T1-T7, T9, T11 AzeCoin, boards, arena matched stake
- Did: `Core/Data/Games.lua` (COIN, Money/Coins/WholeCoins/IsStake, `boards` section, Flip -> NoteFlip), `Core/Data/Wallet.lua` (20 AzeCoin grant, per-game DAILY_WIN_CAP + casinoDay.n, NormalizeCoins), new `Core/Data/Boards.lua` (both TOCs, tests/run.lua), Runner/LaneRunner pay removed + board submit, Survivor/Slots submit, AzeCaught WeeklyPayout -> tlevel board, Items prices x0.25 (Final Trap 2500), Arena whole-coin wagers + min(A, B) stake + "x:" refund + chat line, Catcher payout every 60 s, protocol minor 1, UI (one stake box, Today/This week board, Best/Reward), deDE keys, visible "gold" strings -> AzeCoin.
- Result: all game code converted; tests updated to whole AzeCoin.
- Evidence: `luajit tests/run.lua` -> 306 passed, 0 failed
- Next: tests for boards and the matched stake.

## 2026-12-04 07:38 | DEVIATION | schema, base unit, survivor score, ties, coin pickups
- Did: (1) no schema 5: amounts keep the old base unit (10 000 = 1 AzeCoin = 1 gold), so stored and synced data need no migration; `NormalizeCoins` cuts a part coin once, an old casinoDay resets quietly. (2) Survivor board = seconds survived: the Survivor game has no waves. (3) Ties by value then name (no "earlier time": the board keeps no timestamp per value). (4) Survivor Dash coins pay nothing too (R8, games pay through boards only). (5) The old casino net leaderboard (this week / all time) is replaced by the boards. (6) Head Start's 200 m do not count on the dash board. (7) The matched-stake refund goes to whichever fighter paid more (also the defender).
- Result: spec.md updated (R2, R5, R6, R8, R9, R11, Design, T2, checklist, Decisions).
- Evidence: spec.md
- Next: test_boards.lua, arena matched-stake tests.

## 2026-12-04 07:38 | TEST | boards + matched stake; bug found and fixed
- Did: new `tests/test_boards.lua` (period keys/Ended, submit, streak, ranking ties, payout once + reload, missed periods, forged sections, persisted repair); `tests/test_arena_pot.lua` A>B (refund once across /reload, settles on the matched stake) and A=B (no refund); `tests/test_items.lua` price table; `tests/test_azecaught.lua` tlevel board.
- Result: the persisted paid marks were always dropped on load (`a and s:match()` keeps only the first capture), which would have paid a period again after a /reload; fixed in `Boards.SanitizePersisted`.
- Evidence: `luajit tests/run.lua` -> 306 passed, 0 failed (baseline before the feature: 296 passed)
- Next: docs.

## 2026-12-04 07:38 | DOC | README, CHANGELOG, protocol, doc.md, verify.md
- Did: README (AzeCoin, boards, prices, per-game limit, matched stake), CHANGELOG Unreleased, docs/protocol.md (2.1 section, base unit, casinoDay), doc.md, verify.md. guildgames has no docs/status.md.
- Result: status verifying.
- Evidence: files above
- Next: in-game checks by the user (verify.md checklist); then release 1.1.0 if they pass. Not committed.

## 2026-12-04 07:55 | BUILD | daily limit as won/cap; coin icon on screen, words in hovers
- Did: pool hover and stake warning show "{game}: 120/500" / "Won today: 120/500"; `Model.MoneyText` = number + coin icon (`Model.COIN_ICON` Interface\Icons\INV_Misc_Coin_01, `COIN_MARKUP`), new `Model.MoneyWords` ("25 AzeCoin") for tooltips, chat lines and refusal texts; stake box, arena wager label, board reward column and reward hint use the icon; shop header "Your pool"; stale "1c" stake hint fixed.
- Result: user request (screen: icon, hovers/details: the word).
- Evidence: `luajit tests/run.lua` -> 306 passed, 0 failed
- Next: in-game look of the icon (verify.md checklist); then release.

## 2026-12-04 08:10 | BUILD | wallet history on a click on the money pool
- Did: `Model.WalletHistory` merges the ledger (last 60 bookings) and my record's recent casino plays (20 per game), newest first, with a localized line per kind; `UI/GamesTab.lua` overlay on the game area (When / What / Amount, close button), opened and closed by clicking the pool; pool hover says "Click for the wallet history."; README.
- Result: no new stored data (both sources already existed).
- Evidence: `luajit tests/run.lua` -> 307 passed, 0 failed (new: "a click on the money pool opens the wallet history")
- Next: in-game look; release when the checklist passes.

## 2026-12-04 08:30 | NOTE | cleanup and release 1.1.0
- Did: removed the dead casino leaderboard helpers (`Model.BuildLeaderboardRows`, `Model.PreviousWinner`, `Runner.BoardRows`) and their tests; version 1.1.0 (TOC, Init, dev TOC via deploy), CHANGELOG, RELEASE_NOTES.
- Result: released as GuildGames 1.1.0 (tag guildgames/v1.1.0).
- Evidence: `luajit tests/run.lua` -> 304 passed, 0 failed
- Next: in-game checklist in verify.md; status stays verifying until it passes.
