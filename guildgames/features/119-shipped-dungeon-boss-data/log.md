# 119 Shipped dungeon boss data: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 17:14 | PLAN | Feature created
- Did: scaffolded `features/119-shipped-dungeon-boss-data/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 17:16 | PLAN | spec written (split out of 114/115/116/118)
- Did: wrote spec.md from the requirements moved out of the feature named in its Links line, plus the user's
  decisions that belong here.
- Result: planned.
- Evidence: spec.md
- Next: see spec.md Tasks T1 (119 first: 115-118 and 120-122 need its shipped data).

## 2026-12-11 17:34 | BUILD | T1 reviewed boss list, T3 generator, data, accessors, guard; T2 probe command
- Did: `tools/dungeon_data.py` (new): the reviewed list `BOSSES` (19 dungeons, 172 bosses in fighting order) and
  `NOTES`; reads the Wowhead roster (dungeon part rebuilt from the page cache: `roster-dungeons.json` in the
  scratchpad, as the full run still fetches raids), takes bosses the roster's hostile-only filter dropped (17, e.g.
  Kresh, Plugger, the Dire Maul guards) from the cached zone list, German dungeon names from the German zone page;
  writes `Core/Data/DungeonData.lua` (126 KB: DUNGEONS + 814 CREATURES) and `evidence/bosses.md`.
  `Core/Minigames/Dungeons.lua`: `Info`, `Bosses`, `Creature`, `Name`, `DataVersion`, `Reload`. TOCs and
  `tests/run.lua`: `Core/Data/DungeonData.lua` after CreatureData. `tests/test_dungeon_data.lua` (4 tests).
  `UI/DungeonDev.lua`: `/ggd dungeon models [key]` (one ModelView, display id then npc id per boss, counts drawn).
  Dev copy deployed (4 files written).
- Result: 0 problems in the report; all 172 names read through. Wowhead writes "??" as 9999 (Upper Blackrock Spire):
  treated as unknown. Only 1 dungeon creature is also in the real-game creature library (same model), so the model ids
  are unconfirmed in this client until T2.
- Evidence: `luajit tests/run.lua` -> `614 passed, 0 failed`; generator: `19 dungeons, 172 bosses, 814 creatures, 0 problems`
- Next: BLOCKED on the user: restart the game, `/ggd dungeon models`, `/reload`; then read the journal
  (`dungeon.models`) from SavedVariables, fix ids that do not draw, and set 119 verifying. Raids: user decision.

## 2026-12-11 17:38 | TEST | regenerated from the finished full roster
- Did: reran `tools/dungeon_data.py` on `114/evidence/roster.json` (the full run) instead of the scratch copy.
- Result: `Core/Data/DungeonData.lua` byte-identical to the one built from the cached dungeon pages.
- Evidence: `19 dungeons, 172 bosses, 814 creatures, 0 problems`; `cmp` -> same
- Next: unchanged: the user runs `/ggd dungeon models` after a game restart, then `/reload`.

## 2026-12-11 17:49 | VERIFY | T2 model probe in game
- Did: the user restarted the game and ran `/ggd dungeon models`, then `/reload`; read the journal from SavedVariables.
- Result: every boss's display id draws (172/172); the npc id alone draws 25/172, so the model ids stay in the data.
  verify.md: all rows pass; doc.md written; status verifying.
- Evidence: `[caught.dungeon.models] models drawn: by display id 172/172, by npc id 25/172`
- Next: set done with the commit hash once the user asks for a commit; raids stay out unless the user wants them.
  Then the next feature: 115 (dungeon bubble).

## 2026-12-11 18:10 | DONE | committed
- Did: committed with the other GuildGames work; status done in INDEX.md, spec.md and doc.md.
- Result: done (every verify row passes offline and in game).
- Evidence: commit 31ce923; `luajit tests/run.lua` -> 618 passed, 0 failed
- Next: none for this feature. The dungeon chain continues with 120 (boss ring).
