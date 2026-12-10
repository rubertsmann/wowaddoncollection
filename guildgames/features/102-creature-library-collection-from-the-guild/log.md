# 102 Creature library collection from the guild: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-10 16:35 | PLAN | Feature created
- Did: scaffolded `features/102-creature-library-collection-from-the-guild/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-10 16:55 | DEVIATION | Collect from the live build, keep answers in the build that asked
- Did: the dev build has its own prefix (GGamesDev): live clients never hear it. spec.md updated: the button works in both builds, the answers are kept where asked, the generator reads both files; answers also include every character's seen list
- Result: spec matches the build
- Evidence: Core/Net/Communication.lua (prefix from addon.PREFIX), tools/pipeline dev prefix
- Next: build

## 2026-12-10 16:55 | BUILD | T1-T4 messages, answer, receive, button, option, generator
- Did: new `Core/Minigames/CreatureCollect.lua`, new `Core/Game/CreatureShare.lua`; Sync/Communication handlers for CREQ/CLIB; protocol 2.4 (`Core/Base/Init.lua`, tests/run.lua, test_load); `CreatureLibrary.SanitizePersisted` keeps collected/last; `UI/Window.lua` maintainer button (x 40, beside the builds button) with summary tooltip; `UI/AzeCaughtOptions.lua` "Share creature knowledge"; `tools/creature_library.lua` merges collected creatures and per-language names (learned/collected entries hold a table; before this they would have lost their names); 13 deDE strings; docs/protocol.md, README, CHANGELOG; new tests/test_creature_collect.lua (6); regenerated CreatureData.lua: identical
- Result: offline green
- Evidence: `luajit tests/run.lua` -> 524 passed, 0 failed
- Next: deploy (TOC change: game restart); user checklist 1-3; step 4 after a release with guild members

## 2026-12-10 17:08 | VERIFY | In-game QA by the user (dev build, alone)
- Did: user: "button worked"; asked to make it default on: answering is already on by default (no stored choice = on)
- Result: checklist 1-3 pass; step 4 (the guild answers) needs the live build with this version on several members
- Evidence: user report 2026-12-10
- Next: stays verifying until the first collection after a release (step 4)

## 2026-12-10 17:51 | NOTE | Released in 1.5.0
- Did: shipped with GuildGames 1.5.0 (protocol 2.4)
- Result: verifying
- Evidence: release commit of 1.5.0
- Next: once members run 1.5.0: maintainer clicks the collect button in the live build, then regenerate CreatureData (tools/creature_library.lua)
