---
name: guildgames-new-npc-dialogue
description: Use when adding, changing, reviewing or removing what an NPC says in GuildGames (AzeCaught) before or after a companion duel (the NPC duel dialogue window), when writing special lines for a character such as a boss, faction leader or vendor, when changing the generic dialogues of a tier (normal, elite, rare, boss), when collecting npc ids for new dialogue entries, or when a dialogue page is cut off, shows a raw {placeholder} or the data check fails.
---

# Adding NPC duel dialogue lines (GuildGames)

A click on the NPC duel icon (right of a targeted NPC's nameplate) opens a small dialogue window: the NPC's portrait,
name and its pages, then my two replies (fight / leave). After the duel an NPC with own lines says one line in chat.
Everything it says is **data** in one file: `guildgames/Core/Data/NpcDialogueData.lua`. No code change is needed for
a new NPC. Logic: `Core/Minigames/NpcDialogue.lua` (pure); window: `UI/NpcDialogueView.lua`. Feature folder:
`guildgames/features/106-npc-duel-dialogue/`.

Dialogue text is **English only** for now (not `Text[...]`, no deDE entry). Only the window's chrome is localized.

## 1. Find the npc id
- In game: target the NPC, `/ggd npcduel` prints its id (`npc 4949:...`), or `/ggd npcdialog` opens its current
  dialogue (generic or own).
- From collected data: the creature library (`Core/Data/CreatureData.lua`, `/ggd creatures <npc id>`) and the
  players' SavedVariables hold ids, names, classification and levels of NPCs the guild met.
- Ask the user for the ids when they name characters; do not guess an id from memory without saying so (mark a
  guessed id in the log, and check it in game with `/ggd npcduel`).

## 2. Ask (one message, defaults in brackets)
- Which NPC (name + id), its tone (proud boss, friendly vendor, ...).
- How many dialogues [2], pages each [2-4]. A boss should name its team (`{team}`, `{count}`).
- Own replies? fight [generic "Let's fight!"], leave [generic "Maybe another time."].
- Lines after the duel: `won` (the NPC won) and `lost` (the NPC lost) [1-2 each, optional].

## 3. The entry
```lua
NPCS = {
    [10181] = {
        name = "Lady Sylvanas Windrunner",   -- for people reading the file and the preview
        class = "elite",                     -- preview only (/ggd npcdialog without the NPC): worldboss, elite, rare, normal
        dialogues = {                        -- one is picked per meeting (npc id + how often I met it)
            { "page 1", "page 2", "page 3" },
            { "page 1", "page 2" },
        },
        fight = "For the glory of the duel!",   -- optional, at most 40 characters
        leave = "Forgive me, my Queen.",        -- optional
        won = { "line" },                       -- optional: the NPC won
        lost = { "line" },                      -- optional: the NPC lost
    },
}
```
Placeholders: `{name}` the NPC, `{player}` my character (no realm), `{team}` "A, B and C" (a boss's own lead left
out; "no one" when empty), `{count}`, `{level}` (fight level). Limits: at most `NpcDialogue.MAX_PAGES` (5) pages of
`MAX_PAGE_CHARS` (200) characters; replies 40; no `|` (colour codes break the escaping). Unknown fields or
placeholders fail the check. Write original lines: in the spirit of the character, not quotes copied from the game.

Generic dialogues (`GENERIC.normal|elite|rare|boss`) are used for every NPC without an entry; add variants there to
make ordinary NPCs less repetitive.

## 4. Check and preview
- `cd guildgames && luajit tests/run.lua`: `tests/test_npc_dialogue.lua` runs `NpcDialogue.Check()` over the file and
  lists every problem with its place (`NPCS[10181] dialogue 2 page 3: 214 characters, at most 200`).
- Deploy (`python tools/pipeline/deploy.py guildgames` from the repo root), `/reload`, then
  `/ggd npcdialog <npc id>` shows the window without the NPC nearby; `/ggd npcdialog` lists the ids with own lines.
- The tests that name Sylvanas (10181) and Archimonde (17968) expect those two entries; change the tests if they go.

## 4b. Innkeeper lines (the rest tab at an innkeeper's dialog)
The `INNKEEPER` section of the same data file holds what an innkeeper says about my companions
(`Core/Minigames/Innkeeper.lua` picks one dialogue per visit):
- `GENERIC.hurt` (some wounded, none fainted), `GENERIC.fainted` (at least one fainted), `GENERIC.well` (nobody hurt);
  each a list of dialogues, each a list of pages, same limits as the duel dialogues.
- `REPLIES`: `heal` (heals everyone, then the healing parade), `leave`, `well` (the only reply when nobody is hurt).
- `NPCS[npc id] = { name = "...", hurt = {...}, fainted = {...}, well = {...} }`: an innkeeper's own lines; a kind it
  leaves out falls back to the generic one.
- Placeholders here: `{name}` (the innkeeper), `{player}`, `{wounded}` (hurt, fainted included), `{fainted}`. The duel
  placeholders (`{team}`, `{count}`, `{level}`) are errors in this section; `NpcDialogue.Check` reports them.
- Preview: `/ggd innheal [wound]` (target the innkeeper for its own lines; `wound` first wounds the roster).

## 5. Record it
- Log the new entries in the feature folder of the current work (or a new feature for a batch of characters):
  ids, names, where the id came from (in game / library / guessed).
- CHANGELOG line under the unreleased version when players will notice ("Sylvanas and Archimonde have their own
  duel dialogue").
