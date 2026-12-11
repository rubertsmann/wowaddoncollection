# 106 NPC duel dialogue

## What it does
A click on the ready NPC duel icon (right of a targeted NPC's nameplate) opens a small dialogue window at the top
centre instead of starting the duel at once. The NPC's round portrait, its name, and one page of what it says; the
arrow shows the next page. The last page offers two replies: fight (starts the duel, closes the window) and leave.
Escape, the X and entering combat leave too. After the duel an NPC with own lines says one line in chat
("<NPC> says: ...").

## Data
`Core/Data/NpcDialogueData.lua` (English only):
- `REPLIES`: the generic fight / leave replies.
- `GENERIC.normal|elite|rare|boss`: dialogues for every NPC without an entry, by its tier (`NpcDuels.Tier`).
- `NPCS[npc id]`: `name`, `class` (preview), `dialogues` (one picked per meeting), `fight`, `leave`, `won` (NPC won),
  `lost` (NPC lost). Shipped: Lady Sylvanas Windrunner (10181), Archimonde (17968).
- Placeholders `{name}`, `{player}`, `{team}`, `{count}`, `{level}`; limits 5 pages x 200 characters, replies 40,
  no `|`. `NpcDialogue.Check()` lists problems; the offline suite fails on any.
- How to add an NPC: skill `guildgames-new-npc-dialogue`.

## How it works
- `Core/Minigames/NpcDialogue.lua` (pure): `Pick(npc, seed)` (seed = npc id + meetings), `Values`, `Fill`, `Build`,
  `AfterLine`, `Check`.
- `UI/NpcDialogueView.lua`: window from `Layout()`, `Open(npc)`, `Next()`, `Reply("fight"|"leave")`.
- `UI/DuelInvite.lua`: the NPC click opens the window. `UI/NpcDuelButton.lua`: `SayAfter` at the duel's end.
- Dev: `/ggd npcdialog [npc id]` (no id: my target, else the list of ids with own lines).
- Nothing stored or sent.

## Limits
- English dialogue only; no branching, no conditions.
- The page text box wraps; the 200-character limit is meant to fit it (checked in game, see verify.md).

## Verification
See [verify.md](verify.md).
