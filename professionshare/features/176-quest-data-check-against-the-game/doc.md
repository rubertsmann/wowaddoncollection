# Quest data check against the game

Status: verifying | Since version: 2.14.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
When you open a quest of a quest line at an NPC (the offer, the hand-in or the reward page), the addon remembers what the
game showed: who and where, the items and money it asks for, the rewards. In the Quests window a quest whose shipped
data disagrees gets a red question mark; a click lists the data next to what the game showed. Where the data has
nothing (a missing giver, no coordinates, no rewards), the window shows what the game showed, marked "(seen in game)".

## How to use
- UI: Quests flap -> a line -> red question mark on a quest row -> the "Differences to the game" panel.
- Dev build only: `/psd fake qdiff [n]` makes up differences on n random quests (default 3); `/psd fake remove` deletes them.

## How it works
- Data (SavedVariables): schema 13 adds `qseen[questID] = { t, giver, ender, need, money, reward, choice, fake? }`
  (this client only; see `Core/Data/QuestCheck.lua`). Each screen sets only the fields it shows.
- Messages: no change; nothing is sent.
- Modules: `Core/Game/Api.lua` `Api.QuestScreen` (reads the quest frame), `Core/Game/Events.lua` (QUEST_DETAIL /
  QUEST_PROGRESS / QUEST_COMPLETE), `Core/Data/QuestCheck.lua` (record, compare), `Core/View/QuestLineView.lua`
  (mark count, gap filling, panel rows), `UI/QuestCheckWindow.lua` (panel), `UI/QuestLineWindow.lua` (mark).
- Places: zones are compared by name in this client (the data has area ids, the client gives map ids); positions
  closer than 3 map percent count as the same.

## Localization
All panel and tooltip text is translated (deDE). The zone name stored in a record is the one this client showed.

## Limits and known issues
- A quest started from an item has no NPC on its offer screen: only where it was read is kept, and never flagged.
- When the data's zone has no name in this client, the position is not compared.
- Wrong data is still fixed in `tools/questlines/sources.json` and shipped in a release.

## Changelog line
- Quest data check: quest screens of the quest lines are recorded; differences to the data show as a red question mark with a panel; schema 13 adds `qseen`.
- Player line (ProfessionShare in-game change log, English, <= 90 characters, no `|` codes): Quests: a red question mark shows where the game differs from the quest data.
