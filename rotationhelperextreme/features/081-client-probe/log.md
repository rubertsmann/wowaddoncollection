# 081 Client probe: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-06 11:13 | PLAN | Feature created
- Did: scaffolded `features/081-client-probe/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-06 11:14 | PLAN | spec written
- Did: filled spec.md (R1-R7, T1-T5, RF1-RF5); addon scaffolded with tools/pipeline/new_addon.py, dev copy deployed.
- Result: plan ready for the user's go; nothing built yet.
- Evidence: luajit tests/run.lua -> "5 passed, 0 failed"; deploy.py -> "RotationHelperExtreme-Dev: 4 files, 4 written, 0 removed"
- Next: user confirms /shhd prints the version and okays the plan; then T1 (Tally.lua + tests).

## 2026-12-06 11:22 | BUILD | T1-T3 probe built
- Did: Core/Probe/Tally.lua (pure), Core/Game/Api.lua, Core/Probe/Probe.lua, Core/Commands.lua (probe subcommands, schema 1), TOC; tests/test_tally.lua, tests/test_api.lua, tests/test_comments.lua; tests/run.lua loads test files.
- Result: offline suite green, simulator loads it without errors; simulator shows C_AssistedCombat exists, so GetActionSpell and GetRotationSpells are probed too. User reported /shhd works.
- Evidence: luajit tests/run.lua -> "18 passed, 0 failed"; tools/wow-sim.ps1 -> "sim: 0 Lua error(s) in RotationHelperExtreme"
- Next: user restarts the game and runs the in-game checklist in verify.md; then read RotationHelperExtremeDevDB from disk (T4).

## 2026-12-06 11:24 | VERIFY | R5 drag and drop works in game
- Did: read the dev SavedVariables from disk after the user's drops and /reload.
- Result: GetCursorInfo gives "spell", slot, "spell", spellId; ids are rank-specific (classic ranks), names come in the client language (German). No probe run saved yet; Earth Shock not dropped.
- Evidence: RotationHelperExtreme-Dev.lua drops: 17364 Sturmschlag, 10526 Totem der Flammenzunge, 10431 Blitzschlagschild, 425336 Zorn des Scharfsehers
- Next: user runs /shhd probe 300 (idle, then an open-world fight casting the spells), /shhd probe stop, /reload. Note for 082: match spells by name/base spell across ranks, store ids.

## 2026-12-06 11:35 | VERIFY | first combat run read from disk (build 71309, open world, 67 s)
- Did: read the dev SavedVariables after the user's run.
- Result: idle: buffs (id, expiry), totems (name, start, duration), cooldowns, usable, aura-by-id all readable; player mana, player health, target health secret even idle. combat:world (9 samples): GetAuraDataByIndex raises (player and target), GetPlayerAuraBySpellID returns nil (none 41 / ok 0, with Lightning Shield up), totems secret, cooldown start/duration secret, IsSpellUsable readable. 11 casts logged, all filed idle:world, none in combat (unclear: events withheld in combat, or the combat flag came late). Assistant present but IsAvailable false, next spell none. Cast id differs from buff id (Totem des Windzorns 10613 cast, 10609 buff; Lightning Shield cast 945 vs dropped rank 10431).
- Evidence: RotationHelperExtreme-Dev.lua runs[1].contexts / casts / assisted / seenBuffs
- Next: decide with the user: second probe round (cast events per context, combat flag sources, every field of cooldown/aura tables, C_Secrets, action-slot APIs, totem time left) before designing 082.

## 2026-12-06 11:42 | BUILD | T4b probe round 2
- Did: Core/Game/Api.lua (CombatFlags, InInstance, field scans, C_Secrets, action slots, totem time left, aura update, namespaces, error messages), Core/Probe/Probe.lua (three combat sources, all cast/glow/actionbar events counted per context, guarded handlers, refused registrations listed), Core/Probe/Tally.lua (AnyTrue, FlagsLabel, Error, Detail, extra statuses in the report); tests extended.
- Result: offline suite green, simulator loads without errors; no TOC change (a /reload is enough).
- Evidence: luajit tests/run.lua -> "21 passed, 0 failed"; tools/wow-sim.ps1 -> "sim: 0 Lua error(s) in RotationHelperExtreme"
- Next: user runs /shhd probe 300 (idle, then a fight of 30 s or more casting the rotation), /shhd probe stop, /reload; then read runs[#runs] from disk (T4c).

## 2026-12-06 12:13 | VERIFY | round-2 run read from disk; findings in docs/api-findings.md (T4c, T5)
- Did: printed runs[3] of the dev SavedVariables with Tally.ReportLines; wrote docs/api-findings.md.
- Result: casts visible in combat with plain ids; cooldown isActive/isOnGCD, IsSpellUsable, action-slot usable/cooldown flags and GetTotemTimeLeft readable in combat; auras hidden in combat (by index raises "Auras cannot be accessed when secret while tainted", by id/name returns nil); mana and health secret always; assistant unavailable for this shaman. Run 1's "no casts in combat" was a short fight, not a block.
- Evidence: run 185 of 300 s; cast_id combat:world ok 29; cooldown.isActive combat ok 935; totem_time_left combat ok 792; player_buff combat error 197
- Next: user accepts or runs the dungeon pass; write 082's design from docs/api-findings.md.

## 2026-12-06 22:25 | DONE | Probe complete; the dungeon pass came with 085
- Did: the dungeon (instance) contexts were measured in 085's probe runs (rounds 3-6), findings in
  `docs/api-findings.md`; every verify.md row is IN-GAME or OFFLINE
- Result: feature done; the probe stays as a diagnostic (`/shh probe`)
- Evidence: 085 runs with `[combat:instance]` and `[idle:instance]` contexts
- Next: none
