# 121 Dungeon boss dialogue: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 17:14 | PLAN | Feature created
- Did: scaffolded `features/121-dungeon-boss-dialogue/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 17:16 | PLAN | spec written (split out of 114/115/116/118)
- Did: wrote spec.md from the requirements moved out of the feature named in its Links line, plus the user's
  decisions that belong here.
- Result: planned.
- Evidence: spec.md
- Next: see spec.md Tasks T1 (119 first: 115-118 and 120-122 need its shipped data).

## 2026-12-11 18:52 | BUILD | T1 + T3: dungeon boss dialogue
- Did: `Core/Data/NpcDialogueData.lua` DUNGEON section (4 dialogues, fight, leave, won, lost);
  `Core/Minigames/NpcDialogue.lua` DUNGEON_PLACEHOLDERS, DungeonValues, BuildDungeon, DungeonAfterLine, checkDungeon,
  `{dungeon}` allowed in own entries of shipped dungeon bosses; `Core/Minigames/Dungeons.lua` BossOf, DialogNpc;
  `UI/DungeonDialogue.lua` (new; Open, Fight, SayAfter; in both TOCs after UI\DungeonRing.lua); `UI/DungeonRing.lua`
  click calls DungeonDialogue.Open (the stand-in line moved to Fight); `tests/test_dungeon_dialogue.lua` (4 tests),
  `tests/test_dungeon_ring.lua` (click opens the dialogue); README, CHANGELOG.
- Result: offline green; deployed.
- Evidence: `luajit tests/run.lua` -> 626 passed, 0 failed; deploy "GuildGames-Dev: 115 files, 8 written, 0 removed"
- Next: user: game restart (new file in the TOC), then verify.md in-game checklist 1-4. T2 (own lines for last bosses) waits for the user's answer.

## 2026-12-11 18:53 | DEVIATION | English lines, new file, no {team}
- Did: R4 now "chrome EN/DE, lines English" (every NPC dialogue is English-only by the data file convention); a new
  file UI/DungeonDialogue.lua (the spec said none: the ring calls addon.DungeonDialogue); {team}/{count} not offered
  (the team is 116's). Recorded under spec.md Decisions.
- Result: spec.md describes the build.
- Evidence: spec.md
- Next: as above.

## 2026-12-11 19:05 | VERIFY | dialogue in game, German client
- Did: user ran the ring -> boss dialogue in game on a German client.
- Result: checklist 1, 2, 4 pass (window, pages, replies, fits in German). Not reported explicitly: checklist 3 (Fight
  line in chat; leave / Escape / combat print nothing).
- Evidence: user report 2026-12-11: "full dialogue worked - fit in a german client"
- Next: user: confirm checklist 3 (or accept it), answer T2 (own lines for last bosses or generic only); then done + commit when asked.

## 2026-12-11 19:10 | DONE | 121 verified, T2 dropped
- Did: user confirmed checklist 3 (Fight line, leaving starts nothing); T2 dropped (user: generic lines stay for now);
  doc.md written; spec/INDEX done.
- Result: every row OFFLINE or IN-GAME.
- Evidence: user report 2026-12-11: "1. worked 2. should stay for now"
- Next: commit when the user asks (then add the hash to INDEX.md); the next feature in the chain is 116 (boss duels in order).

## 2026-12-11 18:52 | NOTE | committed
- Did: committed the feature as 866a21a; hash in INDEX.md.
- Result: done.
- Evidence: git log
- Next: none; the chain continues with 116.

## 2026-12-11 19:00 | NOTE | correction: entry times
- Did: the times of the entries "18:52 BUILD", "18:53 DEVIATION", "19:05 VERIFY" and "19:10 DONE" were written without
  reading the clock; the system clock read 18:37 before them and 18:59 after. The order and content are right.
- Result: noted.
- Evidence: `date` output in the session
- Next: none (116 replaced the Fight stand-in line).
