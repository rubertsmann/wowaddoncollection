# 115 Dungeon bubble and boss ring: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 16:43 | PLAN | Feature created
- Did: scaffolded `features/115-dungeon-bubble-and-boss-ring/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 16:45 | PLAN | spec written (split from 114)
- Did: wrote spec.md from the user's description of the dungeon experience (114 log, 16:45 DECISION): goal,
  requirements, design, tasks, review focus, decisions, open questions.
- Result: planned; depends on 114's shipped data (`Core/Data/DungeonData.lua`, not built yet).
- Evidence: spec.md
- Next: the user answers this spec's open questions; build after 114 T4b.

## 2026-12-11 17:16 | DECISION | split further (user: "check again if the features can be split even more")
- Did: moved parts into new features: 114 -> 119 (shipped boss data: boss list, generator, guard, SetCreature
  probe); 115 -> 120 (boss ring); 116 -> 121 (boss dialogue); 118 -> 122 (books: drop, shop slot, flavor). The
  shop doubling is 123. spec.md trimmed (goal, requirements, design, tasks, decisions); INDEX titles updated. The
  user: after this split the features stay as they are.
- Result: this spec covers only its own part; the moved requirements live in the new feature.
- Evidence: features/INDEX.md rows 114-123
- Next: as before for the remaining part (see spec.md tasks).

## 2026-12-11 17:59 | BUILD | T1 bubble, T2 texts and docs
- Did: `UI/DungeonBubble.lua` (new: round icon in a gold ring, breathing glow, drag with the spot saved and kept on
  screen, combat hide, own listener on PLAYER_ENTERING_WORLD + 1 s recheck, ZONE_CHANGED_NEW_AREA, REGEN events);
  `Dungeons.BubbleDungeon`; `Model.DungeonBubbleSettings/Spot/Lines`, `Model.DungeonBossListText`;
  `UIHelpers.MakeRound`; 3 deDE texts; both TOCs (after InnkeeperTab); README, CHANGELOG, doc.md;
  `tests/test_dungeon_bubble.lua` (4 tests, the UI file on fake frames).
- Result: built; deployed to the dev copy (TOC change: game restart needed).
- Evidence: `luajit tests/run.lua` -> 618 passed, 0 failed (baseline 614); deploy: "GuildGames-Dev: 113 files, 7 written, 0 removed"
- Next: see the DEVIATION entry below.

## 2026-12-11 17:59 | DEVIATION | listener, data shape, tooltip, click
- Did: spec Design and R2/R3 updated: own listener in the UI file instead of `Core/Game/Events.lua`; the spot is
  `db.ui.dungeonBubble = { left, top }` (like the companion view); the tooltip shows the boss count (the beaten count
  needs 116); a click prints the bosses in chat until the ring (120) exists.
- Result: spec matches the code.
- Evidence: spec.md Design, Decisions
- Next: the user runs the in-game checklist in verify.md (restart the game first: the TOC changed); then T3 is
  ticked and the status set by the result. Next feature after the QA: 120 (boss ring).

## 2026-12-11 18:06 | VERIFY | in game: bubble shows and clicks; no glow visible
- Did: the user's check: the bubble appears, is visible and clickable (after a reload).
- Result: two findings: (1) no glow showed: the action-button border texture glows only near its centre, so at 1.7x
  it sat under the bubble's own disc; (2) the user asked for Ctrl-click to make the bubble disappear.
- Evidence: the user's report in chat
- Next: the BUILD entry below.

## 2026-12-11 18:06 | BUILD | glow rings, Ctrl-click hides
- Did: the glow is now two gold rings of the addon's Ring texture (size +10 and +22, added light, breathing, brighter
  on hover), drawn outside the disc; Ctrl-click hides the bubble until the next dungeon visit (leaving forgets it; a
  reload inside shows it again); a tooltip line (EN/DE) says so; the test covers Ctrl-click, combat's end and re-entry.
- Result: tests green; deployed (no TOC change: /reload is enough).
- Evidence: `luajit tests/run.lua` -> 618 passed, 0 failed; deploy "GuildGames-Dev: 113 files, 3 written, 0 removed"
- Next: the user reloads and checks the glow and Ctrl-click; then the rest of the in-game checklist (drag + reload,
  combat hide, leaving).

## 2026-12-11 18:08 | VERIFY | in game: all checks pass
- Did: the user ran the checklist after the glow fix: glow, hover, click list, Ctrl-click, drag + reload, combat hide.
- Result: "works as expected"; every verify row passes (OFFLINE + IN-GAME); T3 ticked; status stays verifying until
  the commit hash is in the INDEX.
- Evidence: the user's report in chat; verify.md
- Next: set done with the commit hash once the user asks for a commit. Next feature: 120 (boss ring).

## 2026-12-11 18:10 | DONE | committed
- Did: committed with the other GuildGames work; status done in INDEX.md, spec.md and doc.md.
- Result: done (every verify row passes offline and in game).
- Evidence: commit 31ce923; `luajit tests/run.lua` -> 618 passed, 0 failed
- Next: none for this feature. The dungeon chain continues with 120 (boss ring).
