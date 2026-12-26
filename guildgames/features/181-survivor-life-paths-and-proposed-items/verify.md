# 181 Survivor life paths and proposed items: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 777 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 777 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | store with keys checked | `luajit tools/survivor_skills_page.lua` | OFFLINE | "35 abilities, 11 families, 10 proposed, 4 changes, 15 effects" | pass | 2026-12-19 |
| R2 | Proposed tab | `node tools/survivor_skills_page_check.js` | OFFLINE | "survivor-skills.html OK: 35 abilities, 10 ideas, 4 changes, 15 effects, 1 systems" | pass | 2026-12-19 |
| R3 | page check catches breakage | check on a copy with a broken colour field | OFFLINE | exit 1, "FAIL panel of bolt shows undefined" | pass | 2026-12-19 |
| R4 | skill | read through | READ-ONLY | .claude/skills/guildgames-survivor-skills-page/SKILL.md | written | 2026-12-19 |
| RF1 | shipped idea stays in store | generator assert | READ-ONLY | assert in tools/survivor_skills_page.lua | not run with a bad store | 2026-12-19 |
| RF2 | one-way split path | generator assert | READ-ONLY | assert in tools/survivor_skills_page.lua | not run with a bad store | 2026-12-19 |
| look | page looks right in a browser | open the artifact | NOT-VERIFIED | Chrome extension not connected | needs user | |

## In-game checklist (things only the user can do)
- [ ] Open `docs/survivor-skills.html` in a browser: the relation map, the Proposed tab and the Paths & elements tab look right.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
