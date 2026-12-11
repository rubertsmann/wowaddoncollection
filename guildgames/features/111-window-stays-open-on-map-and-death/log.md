# 111 Window stays open on map and death: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 10:43 | PLAN | Feature created
- Did: scaffolded `features/111-window-stays-open-on-map-and-death/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 10:43 | PLAN | Spec written (plan only)
- Did: filled spec.md: cause read from code (UI/Window.lua:577 UISpecialFrames -> client CloseAllWindows on world map and death), approach B (re-open after a client close, Escape unchanged), probe first
- Result: plan ready; the user asked for a plan only, no code
- Evidence: features/111-window-stays-open-on-map-and-death/spec.md
- Next: user answers the duel-view question; then T1 probe in the dev build

## 2026-12-11 10:58 | DECISION | Duel battle view in scope (map only)
- Did: user answer recorded: the battle view also survives the map; death not needed (the duel is cancelled). Added R6, T2b, RF5, shared helper
- Result: plan updated
- Evidence: spec.md Decisions
- Next: wait for the user's go, then T1 probe in the dev build

## 2026-12-11 11:12 | DECISION | Game menu and flight map in scope
- Did: added R7, T2a, RF6: the window also survives the game menu (micro menu) and the flight map; Escape stays the closer
- Result: spec updated; the probe (T1) now also covers the game menu and the taxi map
- Evidence: spec.md Decisions
- Next: wait for the user's go, then T1 probe in the dev build
