# 070 Recipe sources in the detail panel and drop sources: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> "495 passed, 1 failed" (comment audit: a stale path in Discovery.lua, fixed here)
Result after work:    `luajit tests/run.lua` -> "503 passed, 0 failed"

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | sources section for every selected recipe | `load: all TOC files run in order ...` (UI refresh with sources); layout | READ-ONLY | the layout itself needs the game | open | 2026-12-04 |
| R2 | one line per source, "+n more", tooltip | `drops: the detail panel shows the lines that fit ...`, `drops: sources, history and found rows ...` | OFFLINE | 503 passed | pass | 2026-12-04 |
| R3 | loot of a recipe item records a drop once | `load: all TOC files run in order ...` (loot reader with fakes: creature, no source, repeat) | OFFLINE | 503 passed | pass | 2026-12-04 |
| R3 | the same, in the client (GetLootSourceInfo, IsFishingLoot on Forever) | loot a recipe item, `/ps recipes`, Found recipes | NOT-VERIFIED | needs the user | open | |
| R4 | drops shared and listed | `drops: sources, history and found rows ...`; sync path unchanged (record field) | OFFLINE | 503 passed | pass | 2026-12-04 |
| R4 | two members | | NOT-VERIFIED | needs a second member | open | |
| R5 | a 2.1.0 peer keeps the rest | `drops: a client without drops keeps the rest of the record` | OFFLINE | 503 passed | pass | 2026-12-04 |
| R6 | allow-list, escaped names | `drops: a record keeps the newest drops; sanitize refuses ...` | OFFLINE | 503 passed | pass | 2026-12-04 |
| RF1 | 2.1.0 peer receives `d` | as R5 | OFFLINE | 503 passed | pass | 2026-12-04 |
| RF2 | garbage `d` | as R6 | OFFLINE | 503 passed | pass | 2026-12-04 |
| RF3 | loot without a source | load test: container slot without GUID gives nothing | OFFLINE | 503 passed | pass | 2026-12-04 |
| RF4 | item matching several / no recipe | Discovery.MatchRecipeItem unchanged (`discovery: a recipe item is matched ...`) | OFFLINE | 503 passed | pass | 2026-12-04 |
| RF5 | many sources do not overlap the Request controls | FitLines test; real fonts and heights | READ-ONLY | needs the game | open | |

## In-game checklist (things only the user can do)
- [ ] Recipes tab: select a recipe someone knows that a trainer or vendor teaches: "Erlernbar bei:" under the crafters.
- [ ] Shrink the window: the list ends with "+n weitere Quellen" above Menge/Notiz/Anfragen; hover shows all.
- [ ] Loot a recipe item from a mob (targeted): chat "1 neue Rezeptquellen gefunden: Rezept-Gegenstand erbeutet.";
  Misc Items, Gefundene Rezepte shows "Beute von <name>".

## Accepted gaps
- R1, R3 (client), R4 (two members), RF5: released by the user's request on 2026-12-04 ("release the other thing and
  cleanup release and commit push") before the in-game check.
