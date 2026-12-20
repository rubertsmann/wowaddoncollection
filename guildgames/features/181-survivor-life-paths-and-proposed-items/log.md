# 181 Survivor life paths and proposed items: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-19 22:38 | PLAN | Feature created
- Did: scaffolded `features/181-survivor-life-paths-and-proposed-items/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-19 22:45 | BUILD | T1 proposed store and Proposed tab
- Did: new `tools/survivor_proposed_items.lua` (15 effects, 4 changes, 11 ideas, elemental system); `tools/survivor_skills_page.lua` loads and checks it; `tools/survivor_skills_page.html` Proposed tab (split path forks, changes now/new, idea cards, elemental rules/menu mock-up, effect reuse table); spec.md filled
- Result: page regenerated and the artifact updated (version 1797716538-3fb4)
- Evidence: `luajit tools/survivor_skills_page.lua` -> "docs/survivor-skills.html: 35 abilities, 11 families, 11 proposed, 4 changes, 15 effects"; stub-DOM smoke: proposed 2 forks, 11 ideas, 4 changes, 15 effect rows, 6 elements, no undefined/NaN; all 35 previews still run
- Next: user reviews the Proposed tab and answers the open questions in spec.md; then T2 (MaxHealth + vitality scaling)

## 2026-12-19 22:58 | NOTE | Skill for the page and a page check script
- Did: new skill `.claude/skills/guildgames-survivor-skills-page/SKILL.md` (rebuild, check, artifact update, store shapes, shipping an idea, page upgrades); new `tools/survivor_skills_page_check.js` (stub-DOM check of all views, every ability preview, hash routes, counts against the data)
- Result: check passes on the current page and fails on a page with a broken colour field (exit 1, FAIL lines)
- Evidence: `node tools/survivor_skills_page_check.js` -> "survivor-skills.html OK: 35 abilities, 11 ideas, 4 changes, 15 effects, 1 systems, 10500 preview frames"; `luajit tests/run.lua` -> "777 passed, 0 failed"
- Next: unchanged: user answers the open questions in spec.md, then T2

## 2026-12-19 23:08 | DECISION | Elemental afflictions as their own event
- Did: store `systems.elements` rewritten to the user's design (3 element cards -> target menu of free abilities, until none left; thorns, deflect, revenge as targets); schedule from bot levels (sim copy printing levels: ~8/min early, 41 at 5 min, 61 at 13 min end) -> first at 5, every 8; per element a line for attack / thorns / deflect / revenge; "static thorns" idea dropped (storm on thorns covers it); page: schedule strip, flow, two-menu mock-up, element x target table; generator asserts a line per target
- Result: page rebuilt, artifact updated (version 1797717982-da4e)
- Evidence: generator -> "35 abilities, 11 families, 10 proposed, 4 changes, 15 effects"; check -> "survivor-skills.html OK: 35 abilities, 10 ideas, 4 changes, 15 effects, 1 systems, 10500 preview frames"
- Next: user answers the open questions in spec.md (life paths go, element schedule and targets); then T2, elements as a feature of its own

## 2026-12-19 23:15 | DEVIATION | Scope narrowed to the page, store and skill
- Did: the user asked for one big feature for the new abilities and the elements; the game requirements (old R2-R8) moved to feature 182; spec.md, verify.md and the INDEX title now cover only the store, Proposed tab, page check and skill
- Result: status verifying; every row OFFLINE or READ-ONLY except the browser look (Chrome extension not connected)
- Evidence: verify.md
- Next: user opens the artifact and checks the three tabs look right; then done (needs a commit hash once committed)

## 2026-12-20 00:16 | NOTE | Ideas shipped by feature 182
- Did: heartwood, colossus, phoenix, eternal and the four changes left the store; the elements system is marked "shipped" and kept as the rules reference; the page shows the split paths from the game items
- Result: page check OK (39 abilities, 6 ideas)
- Evidence: `node tools/survivor_skills_page_check.js`
- Next: browser look of the page (user)

## 2026-12-20 09:48 | DEVIATION | Proposed tab removed, Paths & elements tab instead (user)
- Did: user asked to update the page to the current state and remove the proposed section. tools/survivor_skills_page.lua no longer reads tools/survivor_proposed_items.lua; it builds the element data from Survivor.ELEMENTS / ELEMENT_* and ELEMENT_TEXT (UI/SurvivorArena.lua). Template: tab "Paths & elements" (split paths from Survivor.ITEMS excludes, element schedule, menu sketch, element by target table); check script counts elements, prompts, forks. Skill guildgames-survivor-skills-page updated. The store file is kept, unread.
- Result: docs/survivor-skills.html rebuilt; artifact updated to version 1797756497-815a
- Evidence: "docs/survivor-skills.html: 39 abilities, 12 families, 6 elements, 8 prompts at most"; "survivor-skills.html OK: 39 abilities, 6 elements, 2 split paths, 11700 preview frames"; Chrome look at the new tab (served copy): split paths, schedule 5..61, menu sketch, table all shown, no clipping after the fork box was made taller
- Next: user decides whether to delete tools/survivor_proposed_items.lua; the other tabs' browser look is still open
