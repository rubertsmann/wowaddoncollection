# 182 Survivor life paths and elemental afflictions: spec

- Status: verifying
- Created: 2026-12-19
- Target version: next GuildGames minor (1.16.0)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Source of the design: `tools/survivor_proposed_items.lua` (changes, items heartwood/colossus/phoenix/eternal,
  systems.elements), shown on the Proposed tab of `docs/survivor-skills.html` (feature 181).

## Goal
Make vitality, undying and the bramble ring worth taking (split upgrade paths, scaling, overgrowth tie-in, a root) and
add elemental afflictions: at set tower levels the player picks 1 of 3 elements, then an owned attack or offensive
passive that receives it, until every such ability has one.

## Requirements
Part A: life paths and bramble
- R1: `Survivor.MaxHealth(run)` is the only place maximum health is computed; it is applied on every pick and every
  tower level, and the gain is healed (never past maximum, never shrinking).
- R2: Vitality: +25 maximum health per level, plus +1 per vitality level for every tower level reached.
- R3: Split paths: `SurvivorItem.excludes`; `Unlocked` refuses an item while the tower owns one it excludes; excludes
  are mutual (a test walks all items).
- R4: Heartwood (upgrade, max 3, requires vitality, excludes colossus): maximum health x(1 + 0.12 per level).
- R5: Colossus (upgrade, max 3, requires vitality, excludes heartwood): `might()` +0.06 per level per 100 maximum
  health (attacks, thorns, venom, revenge, retribution, phoenix).
- R6: Undying: rising fills the overgrowth shield to its cap; safe time 2 / 2.5 / 3 s.
- R7: Phoenix (upgrade, max 3, requires undying, excludes eternal): rising blasts around the tower for 50% maximum
  health per level (x might, radius x reach) and pushes monsters 40 px out.
- R8: Eternal (upgrade, max 3, requires undying, excludes phoenix): undying is ready again 150 / 120 / 90 s after rising.
- R9: Overgrowth: cap 10% of maximum health per level; also offered with undying.
- R10: Bramble ring: 10 px per level (times reach, as feature 185 made it); a monster entering the ring is rooted 0.3 s
  per level, once per monster.

Part B: elemental afflictions
- R11: Prompt levels: first at tower level 5, then every 8 (5, 13, 21, ... 61). On a prompt level the element menu
  opens after the level-up cards of that step are taken; the run stays paused while it is open.
- R12: Targets: owned attacks and the passives thorns, deflect and revenge without an element; native pairs never
  (ice lance/frost, lightning/storm, fireball/fire). One element per ability, never replaced.
- R13: Step 1 offers 3 different elements (fewer when fewer have a free target), drawn with `run.random`. Step 2 lists
  every free target for the chosen element; Back returns to the same 3 elements.
- R14: A prompt level with no free target banks one prompt (at most 1); the bank opens the menu as soon as a target
  becomes free (a new attack or offensive passive is picked). With every owned target filled, no menu.
- R15: The six modifiers per target type as in `systems.elements.elements[].on` (attack, thorns, deflect, revenge),
  numbers in `Survivor.ELEMENT_EFFECTS`; frost chills to 70% speed and never on top of the nova slow; shadow on attacks
  heals 0.5% of maximum health per kill. Strike back sources (thorns, deflect, revenge) never push.
- R16: Burn is its own damage over time beside venom (both tick). Drain heals go through `heal()` (last stand,
  overgrowth apply).
- R17: Arena UI: step 1 uses the level-up card frames (element icon, name, colour rim); step 2 a two-row target grid
  (up to 8 tiles, icons, the per-target line in the tooltip) and a Back button; the HUD icon of an ability with an
  element gets a ring in the element colour with the element in its tooltip. Layout from pure functions, no overlap.
- R18: Run fields only (`run.elements`, `run.elementPrompt`, `run.elementDue`, `run.elementBank`); nothing saved,
  nothing sent; a seeded replay with the same picks is identical.

Part C: balance and docs
- R19: Bot runs (`tools/survivor_sim.lua`, bots picking elements in a fixed order) before and after: the half build
  may last longer by at most 20%, the weak build stays under 2:00, no run reaches the 30 min limit; the numbers are
  logged, and the cap test (`test_survivor_cap.lua`) still holds.
- R20: The skills page shows the shipped abilities (FAMILIES, SUMMARY, ICON, previews) and the store loses what shipped.

## Non-goals
- The other ideas (toxic tips, seeking, frostbite, combustion, sanctuary, berserk): stay in the store.
- Elements on upgrades, defensive passives or retribution (open question Q2).
- Changing payouts, stakes, the daily cap, the bomb.

## Design
Files:
- `Core/Minigames/Survivor.lua` (changed):
  - items: `excludes` field; heartwood, colossus, phoenix, eternal in `ITEMS` (upgrade group) with icons;
    overgrowth requires + "undying"; `ELEMENTS` table (key, icon, color, natives) and `ELEMENT_TARGETS`
    (`"thorns", "deflect", "revenge"` + every attack).
  - `MaxHealth(run)`, `refreshHealth(run)` (called from Choose and the level loop).
  - `might()` + colossus; `DefenseStats` gains `bramble` 10 px, `root` seconds, `undyingSafe`, `phoenix`, `eternal`.
  - hit helpers: `poison(enemy, dps)` (venom), `burn(enemy, dps)`, `chill(enemy, seconds)` (slow timer with
    `enemy.slowFactor`; root = factor 0, `enemy.rooted` once flag), `push(enemy, px)`, `arc(run, from, damage, jump)`
    (the lightning jump search, shared), and `applyHit(run, enemy, damage, source)` used by projectile, chain, strike,
    cleave, nova, strikeBack and the revenge blast; it applies `run.elements[source]` with the line for the target type.
  - undying: `run.undyingReady` replaces `undyingUsed` (0 ready, >0 seconds until ready, `math.huge` used without
    eternal); phoenix blast + push on rise; overgrowth fill.
  - elements: `ElementDue(level)`, `ElementTargets(run, element?)`, `ElementOffer(run)`, `ElementPick(run, index)`,
    `ElementApply(run, key)`, `ElementBack(run)`; `Advance` stays paused while `run.elementPrompt`.
- `UI/SurvivorArena.lua` (changed): ITEM_TEXT for 4 upgrades (one line each), new texts for vitality, undying,
  overgrowth, bramble; `ELEMENT_TEXT`; `ElementLayout(step, count)` pure rects; element card fill reuses the card
  frames; target tiles + Back built once; HUD element rings; phoenix burst and element hit effects through
  `UI/Animate.lua` (burn tint, chill tint, arc zap reuse, quake ring, drain puff).
- `Locales/deDE.lua` (changed): every new Text key.
- `tests/test_survivor.lua`, `tests/test_survivor_abilities.lua` (changed), `tests/test_survivor_elements.lua` (new,
  registered in `tests/run.lua`), `tests/test_games_ui.lua` (layouts), `tests/survivor_bots.lua`,
  `tests/test_survivor_cap.lua`, `tools/survivor_sim.lua` (MaxHealth, element picks).
- `tools/survivor_skills_page.lua` / `.html`, `tools/survivor_proposed_items.lua` (R20, skill
  `guildgames-survivor-skills-page`).
- Data shape: run-only fields (R18). Message shape: none. Saved variables: none.

## Tasks
Part A
- [x] T1 (S): `MaxHealth` + `refreshHealth`, vitality scaling; sim, bots and cap test use `MaxHealth`. Verify: test_survivor vitality test (R1, R2).
- [x] T2 (S): `excludes` in `Unlocked`; mutual-excludes guard test. Verify: offer test (R3).
- [x] T3 (M): heartwood + colossus. Verify: standoff numbers, never both offered (R4, R5).
- [x] T4 (M): `undyingReady`, safe time, overgrowth fill, phoenix, eternal. Verify: two rises with eternal, one without; phoenix blast + push (R6-R8).
- [x] T5 (S): overgrowth cap from max health, requires undying (R9).
- [x] T6 (M): `chill`/`slowFactor` refactor (nova, ice lance, frost aura unchanged in numbers) + bramble root once (R10). Verify: existing slow tests unchanged, root once.
Part B
- [x] T7 (M): hit helpers `poison`, `burn`, `arc`, `push`, `applyHit`; all hit paths through it, no element yet; existing suite green (pure refactor).
- [x] T8 (M): element schedule, bank, offer, pick, back, apply; pause in Advance (R11-R14, R18).
- [x] T9 (L): the 24 modifiers in `applyHit` / strikeBack / revenge (R15, R16). Verify: one standoff per element x target type.
- [x] T10 (L): arena UI: element cards, target grid, Back, HUD rings, effects; `ElementLayout` overlap tests for 1-3 elements and 1-8 targets (R17).
- [x] T11 (S): texts enUS/deDE, tooltips; German longest strings in the layout test.
Part C
- [x] T12 (M): balance: sim before/after (levels, end times), tune numbers, log both tables (R19).
- [x] T13 (S): skills page: FAMILIES (new family "Life upgrades"), SUMMARY, ICON, previews; store cleaned; artifact updated (R20).
- [ ] T14 (S): deploy, in-game checklist in verify.md (icons exist, menus, German), README Survivor section, CHANGELOG, doc.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: frost aura + nova + frost element + bramble root keep monsters off the tower for ever (payout without risk) -> root once per monster, strike back never pushes, a standoff with all slows asserts monsters still reach the wall. T6, T9
2. RF2: a level-up step crosses two prompt levels, or a prompt level and level-up cards in the same step -> cards first, then one element menu per prompt, nothing lost or doubled. T8
3. RF3: element menu with 1 free target or 1 element left; Back after the only element; give up / cash out while the menu is open -> no error, run ends cleanly. T8, T10
4. RF4: colossus x might x element arc/quake feeding each other -> numbers finite, cap test holds, sim not at the 30 min limit. T3, T12
5. RF5: eternal recharge while dead in the same step; phoenix kills a monster that drops a level-up in the rise step -> one rise per ready, events ordered. T4
6. RF6: a seeded replay with element picks is identical (offer drawn from run.random only). T8

## Cross-cutting checklist
- [x] Protocol: unchanged; Survivor runs are local, the guild board gets the time result as before.
- [x] Stored data: none; `survivorPending` unchanged.
- [x] Trust model: n/a, no peer data.
- [x] Localization: new Text keys (4 abilities, 6 elements x name + general line + 4 target lines, menu titles, Back) in enUS (keys) and deDE. T11
- [x] Load order: no new addon files.
- [x] Packaging: no new shipped files; tools/docs stay out of `ship`.
- [x] UI layout: arena 290x200; level-up row of 5 cards (54 px) unchanged; step 1 = CardLayout(3); step 2 = new `ElementLayout` two rows of up to 5 tiles + Back; HUD row unchanged (rings drawn inside the slot). Overlap test for every count. T10
- [x] 3D models: n/a.
- [x] Tests: new `tests/test_survivor_elements.lua`; adversarial cases from Review Focus.
- [x] Docs: README, CHANGELOG, doc.md, skills page.

## Decisions
- 2026-12-20: early monsters are frail (user, after the build): health factor capped at EARLY_HEALTH {0.55,0.55,0.6,0.65,0.7} through tower level 5, then x3.3 per level until the time curve rules (about level 7). Ramp 3.3 keeps the best bot's return at 1.092 (guard 1.164); ramp 1.6 gave 1.323.
- 2026-12-19: one feature for life paths, bramble and elements (user). Feature 181 keeps only the store, page and skill.
- 2026-12-19: split paths are exclusive twins; base abilities scale as well (the request said "and or").
- 2026-12-19: elements are their own event: 3 element cards -> target menu -> applied, until nothing is free; also on
  offensive passives (user). Thorns from the user; deflect and revenge added (they deal damage).
- 2026-12-19: schedule 5 + every 8, from bot levels (about 8/min early, 41 at 5 min, 61 at the 13 min end): 8 prompts
  for at most 8 targets over the whole run; every 5 would fill all 8 by minute 5. Tuned in T12.
- 2026-12-19: icons are picked from paths the addon already uses where possible; new ones are listed in verify.md for the in-game check.

- 2026-12-20: the user said "implement it" without answering Q1-Q3: defaults taken (numbers from the store tuned by the
  sim; no element on retribution; first prompt at level 5).
- 2026-12-20: the element menu lives in run.choices (step 1 element cards, step 2 abilities, Back its own call): the pause,
  the bots, the sim and every test driver work unchanged.
- 2026-12-20: frost chill 70% speed, not the nova slow, and never stacked on it; shadow on attacks per kill (0.5% of max
  health): both first versions held bot runs open past 30:00 (sim, log TEST entry).

## Open questions
- none
