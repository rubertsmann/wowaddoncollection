# 098 Companion duels: daily rotating spellbook shop: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-09 23:31 | PLAN | Feature created
- Did: scaffolded `features/098-companion-duels-daily-rotating-spellbook-shop/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-10 00:20 | PLAN | Questions answered, spec written
- Did: asked the user 5 questions, recorded the answers under Decisions, filled spec.md and verify.md
- Result: planned
- Evidence: user answers 2026-12-09
- Next: wait for 096 T6/T7 (catalog in code, 4-move loadout); 097: answer the open question on book tasks and rank bonus

## 2026-12-10 12:00 | DECISION | Type-bound books on the cards
- Did: R4 card shows the learner types and a "no fitting companion" note (096 R9); offers unchanged (guild-wide)
- Result: planned
- Evidence: 096 log 2026-12-10
- Next: wait for 096 and 097

## 2026-12-10 00:37 | DECISION | Menu placement answered
- Did: recorded the user's placement answers; menus drawn in `097-companion-duels-spellbooks-from-weekly-tasks/evidence/ui-walkthrough.md`
- Result: spec.md requirements and Decisions updated
- Evidence: user answers 2026-12-10
- Next: unchanged (097: open question on book tasks and rank bonus; 098: wait for 097)

## 2026-12-10 13:00 | DECISION | Spec made concrete
- Did: R1 pick formula and legendary rule; R5 banner state `seen`; RF1 one behaviour (refuse "The offer changed."); target 1.6.0
- Result: no unknowns left
- Evidence: code read 2026-12-10 (Duel.lua, DuelMoves.lua, Arena.lua, Challenges.lua, Items.lua, ModelView.lua, Api.lua)
- Next: wait for 096 and 097

## 2026-12-10 15:00 | DECISION | Clean UI: no overlap, icons first
- Did: R6: icon rows, Sold stamp, clock, glow instead of the status line, star badge, layout test (T6)
- Result: planned; rules in `docs/ui-rules.md`
- Evidence: user messages 2026-12-10 ("make sure that ui doesnt overlap not even a little", "make clean ui a priority", icons instead of explaining text, particles and animations for abilities)
- Next: unchanged

## 2026-12-10 15:56 | BUILD | T1-T6 book shop, Shop sections, star, glow, dev preview
- Did: new `Core/Minigames/BookShop.lua` (offers, buy, marks, legendary star state, sanitize; AzeCaught sanitize and wallet reset call it), new `UI/BookShopView.lua` (rows, clock, buy, refusal texts); `ShopView.Layout`/`Placer`/`SelectSection` (Items / Spellbooks switch, the pool as a coin amount); AzeCaughtPanel: star on the Shop tab (`widgets.shopStar`), `MarkSeen` on opening the Shop, `GlowView` on every tab, clock tick; DuelDev `/ggd books`, icons check covers the shop icons; TOCs, tests/run.lua; 7 deDE strings; tests: new tests/test_book_shop.lua (4), test_load "spellbook shop does not overlap" and the buy flow in the window test; README, CHANGELOG
- Result: offline green
- Evidence: `luajit tests/run.lua` -> 511 passed, 0 failed
- Next: deploy, user QA (verify.md in-game checklist, game restart)

## 2026-12-10 15:56 | BLOCKED | In-game QA
- Needs: the user, after a game restart: verify.md in-game checklist 1-5
- Next: tick rows from the user's report; then done

## 2026-12-10 16:07 | TEST | QA: the Buy button could not be clicked
- Did: user report "i cannot click on the buy button in the shop menue". Cause (read): each offer row is a mouse-enabled frame (tooltip) at the same frame level as its Buy button, created before it, so it could take the click; and Buy was disabled without a reason when a refusal applied (for example not enough AzeCoin). Fix in `UI/BookShopView.lua`: icon, warning, Buy and Sold sit 5 levels above the row; Buy stays clickable, a refusal answers in the status line and in its tooltip (the button is dimmed)
- Result: offline green; needs the user's retry
- Evidence: `luajit tests/run.lua` -> 511 passed, 0 failed
- Next: user retries checklist step 3

## 2026-12-10 16:10 | VERIFY | In-game QA by the user
- Did: the user retried after the Buy fix and checked the shop
- Result: works; verify.md R4, R6 IN-GAME, checklist 1-3 ticked; 4-5 accepted open
- Evidence: user report 2026-12-10 "cleanup - works fine looks good"
- Next: none

## 2026-12-10 16:10 | DONE | 098 closed
- Did: spec, doc, INDEX set to done
- Result: done, not committed
- Evidence: luajit tests/run.lua -> 511 passed, 0 failed
- Next: the 090-098 duel chain is complete; commit and release only when the user asks
