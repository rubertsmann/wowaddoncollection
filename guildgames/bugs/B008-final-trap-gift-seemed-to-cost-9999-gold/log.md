# B008 Final Trap gift seemed to cost 9999 gold: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-29 20:31 | REPORT | Bug created
- Did: scaffolded `bugs/B008-final-trap-gift-seemed-to-cost-9999-gold/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-11-29 20:31 | TRIAGE | gift path spends nothing; only Shop Buy spends 9999g
- Did: read Items.ClaimGift, SlashCommands.gift, Wallet.Spend callers, Items.Buy, ShopView.Buy; read the saved ledger
- Result: the gift never touches the Wallet; the only 9999g spend is a Shop Buy (one click, no confirm). Saved ledger (15:52, before the report) has no trapFinal line, balance ~3652g
- Evidence: Grep `Wallet\.Spend` -> Items.lua:191 is the only item-price spend; SavedVariables ledger tail: last entry catch +9g, b=36522357
- Next: user runs /gg caught wallet (or /reload) to show whether a shop -9999g trapFinal line exists; then H1 (confirm dialog) or H2 (Shop label)

## 2026-11-29 20:34 | NOTE | reporter is another player, not the user
- Did: user said "another player told me that"; updated Report and Open questions
- Result: the user's SavedVariables are not evidence for this report; the TRIAGE balance note does not apply
- Evidence: user message
- Next: BLOCKED on the reporter: their /gg caught wallet lines (shop -9999g trapFinal?), and whether they typed /gg gift or clicked Buy

## 2026-11-29 20:36 | REPRO | /gg gift on live costs nothing (user's account)
- Did: user ran /gg gift on live and reloaded; read SavedVariables (written 20:36:16)
- Result: gift claimed, trapFinal = 1, gifts.trapFinal = true; no shop entry and no wallet spend after the claim. ledger.spent rose 23625000 -> 23632500 only from the food 5000 + water 2500 at 20:29/20:33 (before the gift). Balance 3651g.
- Evidence: journal "2026-11-29 20:35:36 INFORMATION [caught.item.gift] a gift was claimed :: count=1 item=trapFinal"; no [caught.wallet.spend] or [caught.item.buy] line after it
- Next: still BLOCKED on the other player: their /gg caught wallet (shop -9999g trapFinal?) and whether they clicked Buy

## 2026-11-29 20:42 | ROOTCAUSE | balance mixes per-character casino net with the account-wide ledger
- Did: reporter switched characters on the same account (relayed by the user); read Wallet.Breakdown, Games.Get, Store (GuildGamesDB account-wide); added a failing test
- Result: Wallet.lua:101 adds CasinoNet(current character) to the account ledger: switching characters moves the balance by the casino net of the other character, can go negative
- Evidence: luajit tests/run.lua -> "tests/test_wallet.lua:79: the same pool on the other character: expected 100000, got -100000" / "281 passed, 1 failed"
- Next: user picks the fix (one pool per account: sum the casino net of every character of this account, or a wallet per character); then fix, test green, CHANGELOG

## 2026-11-29 21:27 | NOTE | fix planned as feature 060
- Did: user chose a full split per character (multiple guilds per account) and "first character to log in" for the migration
- Result: features/060-saved-data-per-character/spec.md
- Evidence: user answers
- Next: build 060; B008 goes to verifying when its test passes

## 2026-11-29 22:30 | FIX | fixed by feature 060 (state per character)
- Did: see features/060-saved-data-per-character/log.md
- Result: regression tests pass
- Evidence: luajit tests/run.lua -> "290 passed, 0 failed"
- Next: in-game check from verify.md of 060; then fixed

## 2026-11-29 22:59 | VERIFY | released in 0.19.0
- Did: switched characters in game on the dev build (user: "works fine"); release 0.19.0
- Result: fixed: each character keeps its own wallet
- Evidence: GuildGames-Dev.lua 22:52 (inspect: 25 open arena entries on the first character)
- Next: none (closed); tell the reporter the gold went to the Shop purchase on a character with casino winnings or the switch, and 0.19.0 separates characters
