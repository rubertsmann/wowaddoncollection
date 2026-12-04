# 076 Window stays open across reloads and loading screens: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-05 00:08 | PLAN | Feature created
- Did: scaffolded `features/076-window-stays-open-across-reloads-and-loading-screens/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-05 00:11 | BUILD | T1 flag + world events, T2 docs
- Did: `UI/Window.lua` (db.ui.windowOpen set in showFull, cleared by OnHide unless the world is being left; PLAYER_LEAVING_WORLD / PLAYER_ENTERING_WORLD frame; UI.NoteFullHidden / OnWorldLeft / OnWorldEntered; parts.window), test block in `tests/test_load.lua`, CHANGELOG Unreleased, README, doc.md, verify.md
- Result: the extended load test failed before the change and passes after
- Evidence: before `FAIL tests/test_load.lua :: load: all TOC files run in order ...` / `303 passed, 1 failed`; after `304 passed, 0 failed`
- Next: T3 deploy to the dev build (tools/deploy.ps1), user runs the in-game checklist in verify.md

## 2026-12-05 00:11 | BLOCKED | T3 deployed to the dev build, in-game check open
- Did: `powershell -File tools/deploy.ps1` (GuildGames-Dev in the game folder)
- Result: dev build has the change; nothing committed yet
- Evidence: deploy output "wrote ...\AddOns\GuildGames-Dev\GuildGames-Dev.toc"
- Next: the user runs the in-game checklist in verify.md with /ggd (open window -> loading screen, /reload; closed -> stays closed; pet view mode), then commit/release on request
