# 144 Ability view without the spellbooks header: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:07 | PLAN | Feature created
- Did: scaffolded `features/144-ability-view-without-the-spellbooks-header/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:11 | PLAN | Spec filled
- Did: goal, requirements, design (code read: files and lines named in spec.md), tasks, review focus, checklist
- Result: plan ready; split from one request of 10 GuildGames topics into features 139-148
- Evidence: spec.md
- Next: T1 once the user has seen the plan

## 2026-12-17 15:04 | BUILD | T1 header removed, count in the tab tooltip
- Did: `UI/AbilitiesView.lua` (rect, widget and fill removed; Books tab `tooltip` shown on hover), `Locales/deDE.lua`
  (key "Your spellbooks: {n}"), `tests/test_load.lua` (no rect in any layout case; smoke reads the tooltip)
- Result: mutation (rect restored) fails the new layout assert; restored, grep 0 hits for booksHeader
- Evidence: `luajit tests/run.lua` -> 740 passed, 0 failed
- Next: T2 docs

## 2026-12-17 15:05 | VERIFY | Suite green, deployed
- Did: T2 CHANGELOG line; verify.md rows; `python tools/pipeline/deploy.py guildgames`
- Result: all rows OFFLINE; in-game checklist of 3 items
- Evidence: 740 passed, 0 failed; "GuildGames-Dev: 121 files, 3 written, 0 removed" (no TOC change, /reload enough)
- Next: DOC

## 2026-12-17 15:05 | DOC | doc.md written
- Did: doc.md, CHANGELOG, INDEX row 144 -> verifying
- Result: feature built; status verifying
- Evidence: doc.md
- Next: in-game checklist (verify.md) at the end of the chain, then done; next feature 145
