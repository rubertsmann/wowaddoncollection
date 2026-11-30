# 055 Click path gaps: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-28 12:03 | PLAN | Feature created
- Did: scaffolded `features/055-click-path-gaps/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-11-28 12:05 | DECISION | Scope from the click-path review
- Did: spec.md filled from the five gaps of the review; user: "all seem fitting implement in one feature"
- Result: R1-R5, T1-T6; no protocol / schema change
- Evidence: spec.md Decisions
- Next: T1

## 2026-11-28 12:09 | BUILD | T1-T5 implemented
- Did: `Core/View/Model.lua` Model.OrderRow + BuildOrderRows keeps unread-chat rows; `Core/Game/Drops.lua` no clearing on WINDOW_OPENED, Drops.ClearAlerts; `UI/Window.lua` Recipe drops button + menu, UI.Toggle opens Orders on news, exports for the order window, reworded mail status; `UI/OrderWindow.lua` action row, crafter buttons, OrderWindow.RunAction; `UI/Alerts.lua` reworded Auctionator hint; `Locales/deDE.lua`; tests in test_order_chat (RF1) and test_load
- Result: offline suite green
- Evidence: `luajit tests/run.lua` -> 424 passed, 0 failed (baseline 423 passed)
- Next: T6 in game (verify.md checklist, needs the user); then status done
