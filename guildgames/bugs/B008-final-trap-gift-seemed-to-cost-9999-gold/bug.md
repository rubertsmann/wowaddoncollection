# B008 Final Trap gift seemed to cost 9999 gold

- Status: fixed
- Severity: S1
- Reported: 2026-11-29
- Found in: 0.18.x (`/gg gift`, feature 058 Final Trap)
- Fixed in: 0.19.0
- Links: [log](log.md)

## Report
- Who saw it: a guild member (relayed by the user: "another player told me that"); the user's own data cannot show it
- Build / version: live 0.18.0 or 0.18.1
- Where: unknown (after using `/gg gift`)
- What happened (the user's words, relaying): "you added a command to add a one time final trap why did that cost me 9999 gold?"
- Expected: `/gg gift` gives one Final Trap for free, once per account (`Core/Game/Catcher.lua:1688`).
- How often: once

## Reproduction
- Steps: not reproduced yet
- Offline repro: `wallet: switching to another character of the account keeps the balance` (tests/test_wallet.lua):
  an alt wins 20g at the coin and spends 30g; on the main the balance is -10g instead of 10g.

## Hypotheses (not shown yet)
- H1: the Final Trap was bought in the Shop. `Items.Buy` (`Core/Minigames/Items.lua:184`) is the only path that spends
  an item's price (9999g, `Items.lua:72`), and the Shop's Buy button buys on a single click with no confirmation
  (`UI/ShopView.lua:232`). Needs a balance of at least 9999g on the reporter's account (the user's own
  ledger is a different player's and proves nothing here).
- H2: nothing was spent: the Shop row of the gifted trap still shows "9999g" next to "Owned: 1" (`UI/ShopView.lua:197`),
  which reads like a charge.
- Ruled out: `Items.ClaimGift` (`Items.lua:341`) and `SlashCommands.gift` never call the Wallet.

## Root cause
`Core/Data/Wallet.lua:101`: the balance adds the casino net of the CURRENT character's game record
(`Wallet.CasinoNet(myName)`, line 57) to the ACCOUNT-WIDE ledger (`db.caught.ledger`, GuildGamesDB). Casino wins on
one character pay for shop buys that the ledger then charges on every character, so switching characters moves the
balance by the casino net of the character left: gold seems to vanish (or appear), and a balance can go negative.
The reporter switched characters on the same account (relayed by the user). `/gg gift` itself spends nothing
(shown in game on the user's account, see log).

## Fix
- Change: -
- Regression test: -
- Protocol / schema: unchanged
- CHANGELOG: -

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua`: test_wallet "every character of the account has its own wallet; switching never moves gold" | OFFLINE | `290 passed, 0 failed` (FAIL before: `expected 100000, got -100000`) | pass | 2026-11-29 |
| reported symptom gone | dev build, two characters: second 20.00g, first unchanged; user "works fine" | IN-GAME | GuildGames-Dev.lua 22:52 + user | pass | 2026-11-29 |

## Open questions
- Does the reporter's `/gg caught wallet` show a `shop` line of -9999g (note trapFinal)? (needs: reporter)
- Did they type `/gg gift`, or click Buy in the Shop? (needs: reporter)
- Where was the 9999g seen: balance dropped, or a 9999g label? (needs: reporter)

## Accepted gaps
- none yet
