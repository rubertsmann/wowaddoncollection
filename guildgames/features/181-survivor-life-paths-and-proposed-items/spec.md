# 181 Survivor life paths and proposed items: spec

- Status: verifying
- Created: 2026-12-19
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A store of Survivor ideas (`tools/survivor_proposed_items.lua`) shown on a "Proposed" tab of the skills page, a
browser-free page check, and a skill to keep page and store up to date. The game changes moved to feature 182.

## Requirements
- R1: The store holds proposed abilities, changes to abilities, systems (elemental afflictions) and the effect
  catalogue; the generator asserts every key it names.
- R2: The page shows the store on a "Proposed" tab (split path forks, changes, idea cards, elements, effect table).
- R3: `tools/survivor_skills_page_check.js` runs every view, ability preview and route on a stub DOM and fails on
  errors, "undefined", "NaN" or missing entries.
- R4: Skill `.claude/skills/guildgames-survivor-skills-page/SKILL.md` covers rebuild, check, artifact update, store
  shapes, shipping an idea and page upgrades.

## Non-goals
- Any change to the game: feature 182.

## Design
- Files: `tools/survivor_proposed_items.lua` (new), `tools/survivor_skills_page_check.js` (new),
  `tools/survivor_skills_page.lua` / `.html` (changed), `docs/survivor-skills.html` (generated), the skill (new).
- Data / message shape: none (dev tools only, not shipped).

## Tasks
- [x] T1 (M): store, generator checks, Proposed tab. Verify: generator + check.
- [x] T2 (S): page check script. Verify: passes on the page, fails on a broken copy.
- [x] T3 (S): skill. Verify: read through.
- [x] T4 (S): elemental afflictions design in the store (user's two-menu design). Verify: generator asserts a line per target.

## Review Focus
1. RF1: an idea that ships stays in the store -> generator stops ("already a Survivor item"). T1
2. RF2: a split path listed one way only -> generator stops. T1

## Cross-cutting checklist
- [x] Protocol: unchanged (Survivor runs are local; nothing sent)
- [x] Stored data: none (run fields only; survivorPending unchanged)
- [x] Trust model: n/a, no peer data
- [x] Localization: n/a, dev page in English
- [x] Load order: no new addon files (store and page are tools/docs, not shipped)
- [x] Packaging: `tools/` and `docs/` are not in `ship`: checked in tools/pipeline.json
- [x] UI layout: n/a (not the addon UI)
- [x] 3D models: n/a
- [x] Tests: generator asserts + tools/survivor_skills_page_check.js
- [x] Docs: the skill; doc.md

## Decisions
- 2026-12-19: "split paths" read as exclusive twins (take one, the other is gone for the run), and scaling on the
  base abilities as well, since the request said "and or". Numbers are first guesses for the balance run (T8).
- 2026-12-19: game changes wait for the user's go after reading the Proposed tab (stop after each feature).
- 2026-12-19: the user asked for one big feature for the abilities and the elements: game work moved to 182; 181 keeps the store, page and skill.
- 2026-12-19: elements (user design): their own event, not on level-up cards. Menu of 3 element cards -> pick one ->
  menu of owned abilities without an element -> applied; repeats until nothing is free. Also for offensive passives
  (thorns; deflect and revenge added by Claude). Schedule proposed: level 5, then every 8 (8 prompts = 8 possible
  targets, spread over the 13 min run; every 5 would fill all by minute 5, from bot runs). Stored in the proposed store.

## Open questions
- none (game questions are in 182)
