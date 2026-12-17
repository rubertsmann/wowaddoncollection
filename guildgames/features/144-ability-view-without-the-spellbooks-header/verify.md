# 144 Ability view without the spellbooks header: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 740 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 740 passed, 0 failed (new asserts inside existing tests)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | header text and rect gone | test_load layout cases assert no `booksHeader` rect; smoke asserts no widget; mutation (rect restored) fails the layout assert | OFFLINE | 740 passed, 0 failed | pass | 2026-12-17 |
| R2 | count in the Books tab tooltip | test_load smoke: two books given, tooltip "Your spellbooks: 2" | OFFLINE | 740 passed, 0 failed | pass | 2026-12-17 |
| R3 | empty-list note unchanged | code untouched (`booksEmpty` rect and text); layout case books=0 still places it | OFFLINE | 740 passed, 0 failed | pass | 2026-12-17 |
| R4 | dead locale key removed | grep: no "Your spellbooks ({n})" left; locale test green | OFFLINE | 740 passed, 0 failed | pass | 2026-12-17 |
| RF1 | no caller of `widgets.booksHeader` left | grep over the addon: 0 hits; smoke Refresh runs | OFFLINE | 740 passed, 0 failed | pass | 2026-12-17 |
| RF2 | locale file keeps the dead key | grep + locale test | OFFLINE | 740 passed, 0 failed | pass | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] `/reload`, open the Abilities view: no "Your spellbooks (n)" text right of the Books/Items tabs, on both tabs.
- [ ] Hover the Books tab: tooltip "Your spellbooks: n" with your book count (DE: "Deine Zauberbücher: n").
- [ ] With no books: the note "No spellbooks yet. Weekly tasks pay them." still shows under the tabs.

## Accepted gaps
- none
