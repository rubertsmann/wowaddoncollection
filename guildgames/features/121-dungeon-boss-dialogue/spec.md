# 121 Dungeon boss dialogue: spec

- Status: planned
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
- R1 A dungeon boss uses the dialogue view with lines of a new `dungeon` tier (generic) or its own special lines
  where written; placeholders `{boss}`, `{team}`, `{dungeon}` filled from 119's data.
- R2 Fight starts 116's duel; leave / Escape / combat start nothing.
- R3 After the duel the boss says one line (won / lost) as NPC bosses do.
- R4 Texts EN/DE; the data check (`NpcDialogue.Check`) passes.

## Non-goals
- The ring (120), the fight rules (116). Special lines for every one of ~160 bosses (generic tier first).

## Design
- `Core/Data/NpcDialogueData.lua` (changed: `dungeon` tier lines, a few special lines), `Core/Minigames/NpcDialogue.lua`
  (a `{dungeon}` placeholder), `UI/NpcDialogueView.lua` (opened from the ring).
- Data shape: none.
- Pure logic in `Core/Minigames/` or `Core/Data/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [ ] T1 (S): `dungeon` tier lines EN/DE and the `{dungeon}` placeholder; data check. Verify: `luajit tests/run.lua`.
- [ ] T2 (S): special lines for the last boss of each dungeon (optional, with the user). Verify: data check.
- [ ] T3 (S): ring -> dialogue -> Fight; in game: Blackrock Spire's first boss.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a placeholder without a value -> never a raw `{dungeon}` on screen. T1.
2. RF2: a page cut off in German -> the view's fit check. T1.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [ ] Protocol: unchanged (local only), to confirm in build.
- [ ] Stored data: none.
- [x] Trust model: n/a: no peer data.
- [ ] Localization: only ids/keys stored; texts EN/DE through `Text[...]`; boss names from the shipped data per language.
- [ ] Load order: no new file.
- [ ] Packaging: no dev tool shipped; `features/` ignored; `tools/pipeline.json` `ship` unchanged.
- [ ] UI layout: the existing dialogue view.
- [ ] 3D models: the existing dialogue view's model.
- [ ] Tests: listed in Tasks.
- [ ] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: after clicking a boss a similar text plays as the NPC bosses beforehand. (user)
- 2026-12-11: split from 116 (user: split the features further). (user)

## Open questions
- Own lines for the last boss of each dungeon, or generic lines only at first? (needs: user)
