# 071 AzeCoin and guild game boards: spec

- Status: verifying
- Created: 2026-12-04
- Target version: 1.1.0 (protocol 2.1 additive, schema 4 unchanged)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Replace gold (g/s/c) with one flat integer currency, AzeCoin, and pay AzeCoin through guild boards: every game tracks one best value, the top 3 of the guild per game get a daily and a weekly reward.

## Requirements
- R1: Every display, ledger line, price, stake, reward and chat message uses AzeCoin, a single integer (no silver/copper, no `money()` g/s/c formatting). No player-visible "gold" remains (locale keys included).
- R2: Six boards, each with one score per member per period:

  | Board | Game (code) | Score |
  |---|---|---|
  | Dash | Companion Dash (`Runner`, `runner`) | longest run, metres |
  | Survivor | Survivor arena (`Survivor`) | longest survival, seconds (the game has no waves) |
  | Subway | Survivor Dash (`LaneRunner`, `lanes`) | longest run, metres |
  | Coin | Coin Flip (`CoinFlip`) | longest win streak in a row |
  | Lever | Slots (`Slots`) | highest multiplier hit on one spin |
  | TLevel | AZEcaught companion | highest TLevel (today's weekly peak logic) |
- R3: A play counts for a board with or without a wager (free plays count fully).
- R4: Each board has a daily period (UTC day, reset 00:00 UTC) and a weekly period (ISO week, reset Monday 00:00 UTC). The board UI shows the current period's best value per member, highest first; a reset starts empty.
- R5: When a period ends (plus 10 minutes), ranks 1-3 of each board are paid once, by each client for itself, ranking from the guild records it holds. Ranks 4+ get nothing (the old weekly TLevel payout, 25g for everyone else included, is gone).
- R6: Rewards (AzeCoin, same for every board): daily 1st/2nd/3rd = 60 / 40 / 25; weekly 1st/2nd/3rd = 300 / 200 / 120. Ties: higher score first, then name.
- R7: Per-game daily win limit: wagered wins of each game pay at most `DAILY_WIN_CAP[game]` AzeCoin net per UTC day (default 500, per game, replacing the shared 500g cap). Playing never stops; above the limit a win pays nothing; the board score still counts.
- R8: Games pay no AzeCoin per play except wager settlement: the Companion Dash 1g/100 m pay and the Survivor Dash coin pay go. Catch rewards stay. Arena fights, wagers and side bets stay, in AzeCoin, with no board.
- R9: Conversion: 1 gold = 1 AzeCoin. Amounts keep the old base unit (10 000 = 1 AzeCoin), so stored and synced data keep their value with no schema change; at login a balance with a part coin is cut to whole AzeCoin once (ledger "coins"); inventory and companions stay.
- R11: Arena fight wagers meet at the lower stake: once the challenged player accepts with wager B, both fighters stake min(A, B). Whoever paid more gets the difference back on their own client, once per fight (ledger kind "refund", chat line); the pot uses min(A, B) on both sides. Side bets are unchanged. Old counter fights keep their amounts.
- R10: Prices are rescaled so the Final Trap costs 2500 AzeCoin (see Economy); every shop price = round(old gold price x 0.25), minimum 1.

## Economy (baseline for R6/R10)
Target: Final Trap in 2-3 weeks (~17 days) for ~30 min/day, with podiums now and then (Q9: the Final Trap needs podiums).

| Source | Assumption | 17 days |
|---|---|---|
| Catches (rewards unchanged, 1 coin = 1 g) | ~10 catches/day x ~5 | ~850 |
| Daily podiums | ~1 per day over 6 boards, avg ~40 | ~680 |
| Weekly podiums | ~2 per week, avg ~200, 2.5 weeks | ~1000 |
| **Total** | | **~2500 = Final Trap price** |

Other shop items keep their ratio to the Final Trap (x0.25): trap 125, elite 250, rare 375, charms 75, meat 13, war paint 63, bomb 25, feast/toy/elixir floor at 1. A top-3 regular earns far more; a non-podium player only from catches (~6 weeks).

## Non-goals
- No board for the Arena; no change to arena fight rules.
- No anti-cheat beyond today's record sanitizing (boards trust the same peer records as today's TLevel week).
- No real WoW gold is read or moved (unchanged).

## Design
- `Core/Data/Wallet.lua` (changed): base unit kept, `Games.COIN` = 10 000 = 1 AzeCoin; `STARTING_GRANT` 20 AzeCoin; per-game `DAILY_WIN_CAP` table and per-game `casinoDay.n`; `NormalizeCoins` cuts a part coin once.
- `Core/Data/Boards.lua` (new, pure): board list (R2), period keys (`DayKey`, `WeekKey`), `Submit(me, board, value, now)`, `NoteFlip`, `Ranking(records, board, periodKey, me)`, `Payout(me, records, now)` for every ended period not yet paid (`caught.boards.paid["board:key"]`), reward table (R6).
- `Core/Data/Games.lua` (changed): record gets `boards = { [board] = { [periodKey] = best } }`, sanitized by allow-list; `Games.COIN`, `Money`, `Coins`, `WholeCoins`, `IsStake` replace the copper helpers.
- `Core/Minigames/{Runner,LaneRunner,Survivor,Slots}.lua` and `Games.Flip` (changed): report the board score at the end of a play; Runner loses milestone pay, LaneRunner its coin pay; the coin flip streak lives in `caught.boards.streak`.
- `Core/Minigames/AzeCaught.lua` (changed): `WeeklyPayout` replaced by the TLevel board (daily peak added next to weekly `peaks`).
- `Core/Minigames/Items.lua` (changed): prices per R10.
- `Core/Game/Catcher.lua` (changed): `RunPayout` -> `Boards.Payout` 60 s after login, then every 60 s.
- `UI/*` (changed): `Model.MoneyText` shows "{n} AzeCoin"; one stake box; `UI/GamesTab.lua` board per game (Today / This week, Best and Reward columns, reward hint, last period's winner).
- `Locales/*` (changed): "gold" strings replaced.
- Data shape change: `caught.casinoDay.n` per game (an old number resets once); new `caught.boards = { streak, paid }`. Schema stays 4 (no migration needed).
- Message shape change: record gains optional `boards` section (additive, protocol 2.1; 2.0 peers ignore it).
- Pure logic in Wallet, Boards, Games; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): Wallet in AzeCoin, per-game daily cap. Verify: `tests/test_wallet.lua`.
- [x] T2 (M): ~~Schema 5 migration~~ replaced: base unit kept, `Wallet.NormalizeCoins` + casinoDay reset (DEVIATION in log). Verify: `tests/test_wallet.lua`, `tests/test_daily_cap.lua`.
- [x] T3 (L): `Core/Data/Boards.lua`: submit, rank, ties, period reset, payout once per period. Verify: `tests/test_boards.lua`.
- [x] T4 (M): Record `boards` section + sanitize + protocol 2.1 + `docs/protocol.md`. Verify: `tests/test_games.lua`, `tests/test_codec.lua`.
- [x] T5 (M): Game hooks: Runner/LaneRunner metres, Survivor wave, CoinFlip streak, Slots multiplier; Runner pay removed. Verify: per-game tests.
- [x] T6 (S): TLevel board replaces WeeklyPayout. Verify: `tests/test_azecaught.lua`.
- [x] T7 (S): Shop prices x0.25. Verify: `tests/test_items.lua` (Final Trap = 2500).
- [~] T8 (M): UI: coin formatting everywhere, board panels, payout chat lines. Verify: in-game screenshot of each board.
- [x] T9 (S): Locale sweep: no "gold" left. Verify: test greps locale/UI for `gold`, `money(`.
- [x] T11 (M): Arena lower-stake rule (R11): `Arena` fight build + pot use min(A, B); challenger refund once per fight id; notice + chat line. Verify: `tests/test_arena.lua` (A>B, A<B, A=B, counter, refund once after /reload, mixed 2.0/2.1 peers).
- [x] T10 (S): Docs: README, CHANGELOG, docs/status.md, doc.md.

## Review Focus
1. RF1: Day change while logged in (00:00 UTC mid-run) -> score goes to the day the run ended; daily payout fires once. Pinned by: T3.
2. RF2: Login after several missed days/weeks -> each missed period paid at most once, only those with records held; no double pay after /reload. Pinned by: T3.
3. RF3: Peer record with forged board values (negative, huge, wrong key format, unknown board) -> dropped by sanitize. Pinned by: T4.
4. RF4: Migration of a negative or huge copper balance, and a run pending (stake in copper) at upgrade -> converted, never crashes. Pinned by: T2.
5. RF5: Two clients see different rankings (one holds a stale record) -> each pays itself by its own view; documented limit, as TLevel today. Pinned by: T3 + doc.
6. RF6: Challenger's client sees the accept late or twice (/reload, resync) -> refund of A - B paid exactly once; a 2.0 peer (no rule) and a 2.1 peer must not compute different pots: rule only when both run 2.1 (Arena already requires the same version). Pinned by: T11.

## Cross-cutting checklist
- [x] Protocol: additive 2.1 (`boards` optional section; 2.0 peers ignore unknown sections, check `Codec`).
- [x] Stored data: schema 4 kept (base unit unchanged); casinoDay reshaped with a quiet reset; `caught.boards` sanitized on load.
- [x] Trust model: board values allow-listed (known board, key format, integer bounds per board).
- [x] Localization: only board ids/numbers sent; UI text via `Text[...]`.
- [x] Load order: `Core/Data/Boards.lua` after `Wallet.lua`, before Minigames (both TOCs).
- [x] Packaging: new file in TOC; `features/` stays ignored.
- [x] Tests: `tests/test_boards.lua` + updated suites.
- [x] Docs: README, CHANGELOG, docs/protocol.md, doc.md (guildgames has no docs/status.md).

## Decisions (user answers and design choices, newest last)
- 2026-12-04 Q1: Dash = Companion Dash, Subway = Survivor Dash, Survivor = Survivor arena, Coin = Coin Flip, Lever = Slots. Arena keeps AzeCoin wagers, no board.
- 2026-12-04 Q2: Coin = longest win streak, Lever = highest multiplier (stake-free scores).
- 2026-12-04 Q3/Q5: each game its own daily limit = AzeCoin won from wagering per day (e.g. 500).
- 2026-12-04 Q4: two boards per game, daily (UTC day) and weekly (ISO week), each pays its own top 3.
- 2026-12-04 Q6: games pay through boards only (+ catches); wager settlement stays.
- 2026-12-04 Q7: convert balances at a fixed rate, keep items.
- 2026-12-04 Q8: medium effort = ~30 min a day.
- 2026-12-04 Q9: accept that the Final Trap needs podiums.
- 2026-12-04 Q10: TLevel becomes a 6th board; 1 AzeCoin = 1 gold.
- 2026-12-04 (claude): reward table R6 and price factor x0.25 derived in "Economy".

- 2026-12-04 OQ1: keep 1 gold = 1 AzeCoin (existing balances keep their gold value; with x0.25 prices they buy 4x more, accepted).
- 2026-12-04 OQ2: keep the per-game wager cap at 500 AzeCoin a day: a wager risks its stake, so it may pay more.
- 2026-12-04 OQ3: rewards R6 accepted (60/40/25 daily, 300/200/120 weekly).
- 2026-12-04: Arena wagers meet at the lower stake (R11), e.g. challenger 100, challenged 50 -> both 50, challenger gets 50 back.
- 2026-12-04 (claude, build): Survivor board = survival seconds (no waves exist); ties by name only; base unit kept instead of a schema 5 migration; Survivor Dash coins pay nothing (R8); the old casino net leaderboard is replaced by the boards; the Head Start's 200 m do not count on the board; the lower-stake refund goes to whichever fighter paid more.

## Open questions
- none
