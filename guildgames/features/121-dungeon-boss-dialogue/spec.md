# 121 Dungeon boss dialogue: spec

- Status: done
- Created: 2026-12-11
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | split from [116](../116-dungeon-boss-duels-in-order/spec.md); opened from 120, starts 116

## Goal
Clicking the next boss in the ring (120) plays a short dialogue like the NPC boss dialogues (106) before the duel; its Fight button starts the fight, leaving starts nothing.

## Background (what is known before this feature)
- 106 NPC dialogue: `NpcDialogue.Build`, tier lines and special lines per NPC in `Core/Data/NpcDialogueData.lua`,
  `UI/NpcDialogueView.lua` (pages, Fight, leave, Escape, combat). Skill: `guildgames-new-npc-dialogue`.

## Requirements
- R1 A dungeon boss uses the dialogue view with the generic lines of a new `DUNGEON` section or its own special lines
  where written; placeholders `{name}`, `{player}`, `{level}`, `{dungeon}` filled from 119's data (no `{team}`/`{count}`:
  the team is put together by 116).
- R2 Fight starts 116's duel (`DungeonRun.Start`; until 116 a chat line says the duels come later); leave / Escape /
  combat start nothing.
- R3 After the duel the boss says one line (won / lost) as NPC bosses do (`DungeonDialogue.SayAfter`, called by 116).
- R4 Window chrome EN/DE, dialogue lines English like every NPC dialogue; the data check (`NpcDialogue.Check`) passes.

## Non-goals
- The ring (120), the fight rules (116). Special lines for every one of ~160 bosses (generic tier first).

## Design
- `Core/Data/NpcDialogueData.lua` (changed: a `DUNGEON` section: dialogues, fight, leave, won, lost).
- `Core/Minigames/NpcDialogue.lua` (changed: `DUNGEON_PLACEHOLDERS`, `DungeonValues`, `BuildDungeon`,
  `DungeonAfterLine`; `Check` checks the section and allows `{dungeon}` in the own entry of a shipped dungeon boss).
- `Core/Minigames/Dungeons.lua` (changed: `BossOf(npc)`, `DialogNpc(key, index, locale)`).
- `UI/DungeonDialogue.lua` (new, after `UI/DungeonRing.lua`): `Open(key, index)` closes the ring and opens
  `NpcDialogueView.OpenConversation`; `Fight`, `SayAfter`. `UI/DungeonRing.lua`: the click calls it directly.
- Data shape: none.
- Pure logic in `Core/Minigames/` or `Core/Data/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `DUNGEON` section lines (English) and the `{dungeon}` placeholder; data check. Verify: `luajit tests/run.lua`.
- [ ] T2 (S): special lines for the last boss of each dungeon: dropped for now (user 2026-12-11: generic lines stay).
- [x] T3 (S): ring -> dialogue -> Fight; in game (user, German client).

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a placeholder without a value -> never a raw `{dungeon}` on screen. T1.
2. RF2: a page cut off in German -> the view's fit check. T1.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (local only; nothing sent).
- [x] Stored data: none.
- [x] Trust model: n/a: no peer data.
- [x] Localization: nothing stored; the stand-in chat line through `Text[...]` (DE exists); dialogue lines English like all
  NPC dialogue; boss and dungeon names from the shipped data per client language.
- [x] Load order: `UI\DungeonDialogue.lua` after `UI\DungeonRing.lua` in both TOCs (only called at click time).
- [x] Packaging: no dev tool shipped; `features/` ignored; `tools/pipeline.json` `ship` unchanged.
- [x] UI layout: the existing dialogue view (its 200-character page limit is the German fit check).
- [x] 3D models: the existing dialogue view's portrait (`display` from the shipped data).
- [x] Tests: `tests/test_dungeon_dialogue.lua` (4), `tests/test_dungeon_ring.lua` (click opens the dialogue).
- [x] Docs: README, CHANGELOG, doc.md (no docs/status.md in GuildGames).

## Decisions (user answers and design choices, newest last)
- 2026-12-11: after clicking a boss a similar text plays as the NPC bosses beforehand. (user)
- 2026-12-11: split from 116 (user: split the features further). (user)

- 2026-12-11: generic lines only for now; own lines for last bosses (T2) wait for the user. (design)
- 2026-12-11: dialogue lines stay English like every NPC dialogue (data file convention); R4 changed. (design)
- 2026-12-11: a new file `UI/DungeonDialogue.lua`, because the ring calls `addon.DungeonDialogue`. (design)
- 2026-12-11: `{team}`/`{count}` are not offered in dungeon lines: the team is 116's; the check rejects them. (design)
- 2026-12-11: the ring closes when the dialogue opens; leaving does not reopen it. (design)
- 2026-12-11: the last bosses keep the generic lines for now; T2 dropped. (user)

## Open questions
- none
