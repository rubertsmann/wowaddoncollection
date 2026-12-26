# 082 Rule engine, profiles and next-spell window: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-06 11:13 | PLAN | Feature created
- Did: scaffolded `features/082-rule-engine-profiles-and-next-spell-window/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-06 11:14 | PLAN | user decisions recorded, design waits for 081
- Did: goal, draft R1-R7 and the user's decisions in spec.md.
- Result: design, tasks and review focus open until 081's findings.
- Evidence: n/a
- Next: finish 081 T5, then write the design here.

## 2026-12-06 12:56 | DECISION | user: "create some ui - also for tracking these kind of validations"
- Did: took this as the go for 082. Assumed (unanswered): in combat a buff is up until the timer from the player's own cast runs out, out of combat the real aura is read; dungeon probe skipped for now. Added a validation panel (live per-rule checks with value source) as a requirement.
- Result: design written into spec.md from docs/api-findings.md.
- Evidence: n/a
- Next: build pure modules first (Store, Keys, Tracker, Rules) with tests, then State, UI.

## 2026-12-06 13:02 | BUILD | T1-T5 done, T6 partly (window + validation panel; editor not built)
- Did: Core/Data/Store.lua, Core/Data/Keys.lua, Core/Engine/Tracker.lua, Core/Engine/Rules.lua (+ tests/test_engine.lua), Core/Game/Api.lua rotation reads, Core/Game/State.lua, Core/Main.lua, Core/UI/Widgets.lua, Core/UI/Display.lua, Core/UI/Validation.lua, Core/Commands.lua (show/hide/lock/unlock/check/profile/probe), TOC.
- Result: offline suite green, simulator loads without errors. Settings now load at PLAYER_LOGIN (schema 2). TOC changed: the game needs a restart.
- Evidence: luajit tests/run.lua -> "36 passed, 0 failed"; tools/wow-sim.ps1 -> "sim: 0 Lua error(s) in RotationHelperExtreme"
- Next: Core/UI/Editor.lua (profile menu with new/copy/rename/delete, drop zone for rules, rule rows with toggle/up/down/delete and status dot, condition rows: enabled, kind menu, spell menu or drop, slot menu, seconds box, NOT, delete), /shh opens it; then user test in game (T7). Simulator screenshot of the validation panel not looked at yet.

## 2026-12-06 18:51 | BUILD | Minimap button
- Did: Libs (LibStub, CallbackHandler, LibDataBroker, LibDBIcon copied from guildgames/Libs) in TOC and pipeline.json ship; Core/UI/Minimap.lua (left click: window, right click: validation panel, drag: move; addon compartment entry); Store keeps `minimap` settings; `/shh minimap` hides/shows it.
- Result: works offline and in the simulator; not yet seen in game.
- Evidence: luajit tests/run.lua -> "36 passed, 0 failed"; wow-sim -> "sim: 0 Lua error(s) in RotationHelperExtreme"
- Next: user restarts the game and checks the button; open questions: priority-macro test (one key), clickable spell bar; then Core/UI/Editor.lua.

## 2026-12-06 18:56 | BUILD | T6 rule editor
- Did: Core/UI/Editor.lua (profile menu: switch/new/copy/rename/delete with confirm; drop zone and rule rows: enabled, icon, up/down/remove, live dot; selected rule: "ready and usable" toggle, condition rows: enabled, not, kind menu, spell menu or drop / totem slot menu, seconds box, remove, live dot; Add condition); Store.AddCondition/SetConditionKind/RemoveCondition + test; Main ticks while the editor is open and feeds its dots; `/shh` (no argument) and minimap left click open it.
- Result: T6 built; fallback-duration field for buffs/debuffs still not in the UI.
- Evidence: luajit tests/run.lua -> "37 passed, 0 failed"; wow-sim shot with sample rules -> "sim: 0 Lua error(s) in RotationHelperExtreme", rows and condition line laid out correctly.
- Next: T7 in game (restart game: TOC changed). Open: priority-macro test (one key), clickable spell bar decision.

## 2026-12-06 19:47 | DECISION | Design rounds asked by the user: easy to understand, debug, verify; priorities and "this or that"; spell catalogue
- Did: user asked for more design rounds, per-spell/condition priority with target effects, and an id-range scan for a catalogue of effects. Chosen: rule order stays the priority (shown as "Priority N"); a rule matches ALL or ANY of its conditions (`rule.match`); "Debuff on target" renamed "Effect on target"; catalogue scans spell names by id range in slices (session only, not saved).
- Next: build.

## 2026-12-06 19:47 | BUILD | Three design rounds
- Did: Rules.Describe (conditions as sentences), any-of matching; Journal (fights: recommendation vs. cast, 0.5 s grace, last 5 kept in `fights`); Catalog (id-range scan, name/id search); Api.LookupSpellName (uncached), SetTooltipSpell; State test mode (hideAuras); Main records fights, casts in the history, Main.Refresh after edits; Editor rewritten (priority numbers, NOW/next/fail tags, rule tooltips, status line "why", when/unless, sentence + live value per condition, ALL/ANY switch, replace spell on the icon, catalogue buttons, empty-state steps, legend); Validation rewritten (pause, copy report, fights view, test mode, sentences, casts); Picker (catalogue window); commands fights/scan/find/test.
- Result: simulator rounds found and fixed: clipped drop text; editor dots stale after edits (now evaluated at once); validation panel blank when its evaluation predates a rule change (now evaluated on redraw, unevaluated rules shown as NEW); "unknown" detail now "not read yet"; scan range boxes follow the command.
- Evidence: luajit tests/run.lua -> "41 passed, 0 failed"; wow-sim -> "sim: 0 Lua error(s) in RotationHelperExtreme"; shots of editor, validation live, fights view, catalogue scan.
- Next: T7 in game (restart: TOC changed): build a rotation, fight, check /shh fights and a copied report.

## 2026-12-06 22:20 | VERIFY | States written down
- Did: verify.md rows from the offline suite, the user's in-game reports and the dev SavedVariables (5 fights scored,
  5 profiles, learned durations); doc.md written; status verifying
- Result: R1, R2, R4-R6, R12 IN-GAME; R3, R7, R9-R11 OFFLINE; R8 (validation panel in a fight) NOT-VERIFIED
- Evidence: `luajit tests/run.lua` -> "50 passed, 0 failed"; sim "0 Lua error(s) in RotationHelperExtreme"
- Next: user: a fight with `/console scriptErrors 1` and `/shhd check` open; `/shhd find` once; then done
