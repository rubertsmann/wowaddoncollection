# 121 Dungeon boss dialogue: documentation

## What it does
In a dungeon, a click on the glowing next boss in the boss ring (120) closes the ring and opens the NPC dialogue
window: the boss's round portrait, its name, a few pages of what it says, then two replies. Fight starts the boss duel
(116; until then a chat line says the boss duels come in a later version). Leaving, the close button, Escape or
entering combat start nothing. After a boss duel the boss says one line in chat (won / lost), once 116 calls it.

## How to use it
Inside a Classic dungeon: click the dungeon bubble, then the glowing boss. Arrow for the next page, then a reply.

## How it works
- Lines: `Core/Data/NpcDialogueData.lua`, section `DUNGEON` (`dialogues`, `fight`, `leave`, `won`, `lost`). A boss
  with its own `NPCS[npc id]` entry uses that instead (a reply or after-kind it leaves out falls back to `DUNGEON`).
- Placeholders: `{name}` boss, `{player}` my character (no realm), `{level}` its level, `{dungeon}` the dungeon's name
  in the client's language. `{team}` / `{count}` are rejected in dungeon lines (the team is put together by 116);
  `{dungeon}` is rejected in entries of NPCs that are no shipped dungeon boss (`Dungeons.BossOf`).
- Pure: `NpcDialogue.BuildDungeon`, `DungeonValues`, `DungeonAfterLine`; `Dungeons.DialogNpc(key, index, locale)`
  makes the boss a dialogue NPC from the shipped data (level `hi`, `cls`, `disp`, `dungeon`, `index`).
- UI: `UI/DungeonDialogue.lua` `Open(key, index)`, `Fight(key, index)` (calls `DungeonRun.Start` when it exists),
  `SayAfter(key, index, bossWon)`; it uses `NpcDialogueView.OpenConversation`.
- One variant per meeting: seed = npc id + times met (`NpcDuels.Record(npc).f`).
- Nothing stored, nothing sent.

## Limits and known issues
- Dialogue lines are English only, like every NPC dialogue; names and the window are localized.
- Every boss speaks the generic lines; own lines for last bosses were left out for now (user decision).
- Fight does not start a duel until 116.

## Verification
See [verify.md](verify.md): offline 626 passed, 0 failed; in game on a German client by the user (2026-12-11).
