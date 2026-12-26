# B027 Closing a dropdown menu shows a secret value scroll error: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-25 23:51 | REPORT | Bug created
- Did: scaffolded `bugs/B027-closing-a-dropdown-menu-shows-a-secret-value-scroll-error/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-25 23:52 | TRIAGE | live journal and Blizzard's menu source read
- Did: read the live SavedVariables (saved 23:49), Blizzard's `Menu.lua`, `ScrollBox.lua`, `DropdownButton.lua` (forever branch) and our dropdowns
- Result: the error is a dropdown menu closing with a secret height; whose dropdown and why it is secret are not shown
- Evidence: no journal line at 23:40:53; "2026-12-25 23:27:55 ... reason=combat in an instance"; "23:40:11 [window.effectText]"
- Next: BLOCKED on the user: which dropdown, and when it fails again, hover it and run
  `/run local f=GetMouseFoci()[1] while f do print(f:GetDebugName(),f:IsAnchoringSecret(),f:HasAnySecretAspect()) f=f:GetParent() end`
