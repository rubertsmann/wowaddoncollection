# 069 Recipe discovery: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 482 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 496 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | readers: index scan, trainer, merchant, bags, learned with source | test_load (Api.ReadRecipeByID, DiscoveryReaders.ReadTrainer with fakes); in game: checklist 1-5 | OFFLINE + IN-GAME (index, bags) | 496 passed; SavedVariables 21:53: index 2503 complete, found fact 11468:i:9297 (skill 240), readers "1 items, 1 matched" | index and bag reader proven in game; trainer, vendor, learned open | 2026-12-03 |
| R2 | only new facts; prune covered | "discovery: only new facts are recorded ...", "... dropped on load and on receipt" | OFFLINE | 496 passed | pass | 2026-12-03 |
| R3 | sync HELLO.drev / WANTD / FOUND, protocol 3.1 | "discovery: found records sync ..."; test_hardening pins 3.1 | OFFLINE | 496 passed | pass; two members open | 2026-12-03 |
| R4 | limits 500 facts, sanitize | "discovery: a record keeps the newest facts; sanitize refuses ..." | OFFLINE | 496 passed | pass | 2026-12-03 |
| R5 | details from the index, catalog unchanged | "Not learned ..." (RecipeDetail from the index) | OFFLINE | 496 passed | pass | 2026-12-03 |
| R6 | "Not learned" toggle, off by default, proven only, Mine only scope | "discovery: Not learned adds proven recipes ..." | OFFLINE | 496 passed | pass; look in game open | 2026-12-03 |
| R7 | Found recipes history with place | "discovery: found rows ..."; test_load refresh in "found" mode | OFFLINE | 496 passed | pass; look in game open | 2026-12-03 |
| R8 | dataset tool | test_recipe_dataset.lua (merge, determinism, no names, shipped file round-trips) | OFFLINE | 496 passed | pass | 2026-12-03 |
| R9 | clean / reset | "discovery: clean wipes found records and the index ..." | OFFLINE | 496 passed | pass | 2026-12-03 |
| R10 | index scan in background, combat pause, resume | resume: "recipe index: an unfinished read resumes ..."; in game after a restart | IN-GAME (read) | SavedVariables ProfessionShare-Dev.lua: recipeIndex complete, 2503 recipes, build 1.60.1.71139, deDE, 31 s | read completes; combat pause READ-ONLY | 2026-12-03 |
| R11 | item -> recipe by name, crafted item, profession; no guess | "discovery: a recipe item is matched by ..." | OFFLINE | 496 passed | pass | 2026-12-03 |
| RF1 | known fact -> nothing, no rev bump | "only new facts ..." (rev unchanged) | OFFLINE | 496 passed | pass | 2026-12-03 |
| RF2 | trainer opened 5 times -> one read | test_load (second ReadTrainer adds nothing); HELLO coalescing is Communication.RequestHelloSoon | OFFLINE | 496 passed | pass | 2026-12-03 |
| RF3 | forged / oversized FOUND | "sanitize refuses ...", forged FOUND in the sync test | OFFLINE | 496 passed | pass | 2026-12-03 |
| RF4 | older dataset peer | "... dropped on load and on receipt" (Put prunes) | OFFLINE | 496 passed | pass | 2026-12-03 |
| RF5 | index-only ids never listed | Not learned test (index-only recipe 9058/9059 rows only when known; 777 dataset-only skipped) | OFFLINE | 496 passed | pass | 2026-12-03 |
| RF6 | toggle off -> table unchanged | Not learned test ("off by default") + all older Model tests unchanged | OFFLINE | 496 passed | pass | 2026-12-03 |
| RF7 | scan cost per frame | adaptive slice in RecipeIndexScan.lua | NOT-VERIFIED | needs the in-game check (no stutter, time to complete) | open | |
| RF8 | name differs / same name twice | "a recipe item is matched by ..." (crafted item, ambiguous, profession) | OFFLINE | 496 passed | pass | 2026-12-03 |
| RF9 | Not learned row click (recipe not in the catalog) | tests/test_load.lua (spell load answered inside the request); in game after /reload | IN-GAME | user: "displayed correctly no errors shown"; bug B011 | pass | 2026-12-03 |

## In-game checklist (things only the user can do)
- [x] 1. `/reload`, wait about a minute, `/psd recipes`: "N recipes, complete" (about 2500), no stutter while it read.
      2503 recipes, complete, 31 s (SavedVariables 21:49); stutter not reported.
- [x] 2. `/psd discovery`: index per profession close to the earlier probe scan (LW 592, BS 506, Tailoring 470, ...).
      devChecks.discovery 21:53:23: LW 592, BS 506, Tailoring 470 (equal); total index 2503, dataset 654, found 1,
      known 56, proven 655, not learned 599, unproven 1848, new in found 1.
- [ ] 3. Open a profession trainer: chat "Found N new recipe sources: trainer <name>."; open it again: nothing.
      `/psd discovery` then shows the found facts and "1 npcs read".
- [ ] 4. Open a vendor that sells recipes: "... vendor <name>." with the recipe items matched (Misc Items, Found recipes).
- [ ] 5. Learn a recipe (trainer, item): Found recipes shows it with the right source (or nothing new when already known).
- [ ] 6. Recipes tab, "Not learned": grey rows with the "Learn it from" lines; "Mine only" narrows to my professions.
- [ ] 7. Two members on 3.1: the second sees the first's found facts after the HELLO (Found recipes).

## Accepted gaps
- 2026-12-03 22:01, the user ("couldnt very it ingame but it should work"): the rest is accepted without an in-game run: the Show
  menu, the trainer, recipe vendor and learned readers (R1 rest, checklist 3-5), the Not learned view with Mine only
  (checklist 6 beyond the row click), the combat pause and stutter (R10 rest, RF7), and the two-member sync (R3,
  checklist 7). Offline: "496 passed, 0 failed".
