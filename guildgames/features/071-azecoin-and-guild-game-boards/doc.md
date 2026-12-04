# 071 AzeCoin and guild game boards

## What it does
- The money pool is counted in **AzeCoin**, one whole number. Old balances: 1 gold = 1 AzeCoin; a part coin is cut once at login.
- Six **guild boards**, each for **Today** (UTC day) and **This week** (ISO week, Monday 00:00 UTC):

  | Board | Counts |
  |---|---|
  | Companion Dash | longest run (m; a Head Start's 200 m do not count) |
  | Survivor | longest survival (seconds) |
  | Survivor Dash | longest run (m) |
  | Coin flip | longest win streak |
  | Slots | highest multiplier on one spin |
  | TLevel | highest companion TLevel |

  Free plays count. When a period ends, places 1-3 get daily 60/40/25 or weekly 300/200/120 AzeCoin.
- Games pay no AzeCoin per play (no Dash meters pay, no Survivor Dash coin pay, no weekly TLevel payout); wagers stay. Each staked game has its own daily win limit, 500 AzeCoin net.
- Shop prices are a quarter of the old gold prices (Final Trap 2500, Magic Trap 125, charms 75; care items 1).
- Arena fights: both fighters stake the lower wager; whoever offered more gets the rest back once, with a chat line.

## How to use
- `/gg` -> any game: the sidebar shows that game's board, **Today** / **This week** above it, columns Best and Reward (hover a row for the payout). Below: last period's winner.
- Payouts arrive by themselves (chat line per podium place), 10 minutes after the period ends or at the next login.
- Dev build: `/ggd caught week` settles ended periods at once.

## How it works
- Pure module `Core/Data/Boards.lua`; record section `boards` (protocol 2.1, additive) and local `caught.boards = { streak, paid }`. Details: `docs/protocol.md` "AzeCoin and guild boards".
- Amounts keep the old base unit (10 000 = 1 AzeCoin) so 1.0 records and saved data need no migration (schema 4).

## Limits
- Each client pays itself from the records it holds: a member with a stale record of someone may rank differently (same as the old weekly TLevel payout).
- Values are self-reported and only bounds-checked (trust model unchanged).
- The Survivor game has no waves, so its board counts seconds survived.

## Verified
See [verify.md](verify.md): all requirements OFFLINE (306 tests); the in-game look (T8) still needs the user.
