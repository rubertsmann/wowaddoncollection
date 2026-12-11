# 106 NPC duel dialogue: spec

- Status: done
- Created: 2026-12-11
- Target version: 1.6.0 (unreleased)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A click on the NPC duel icon opens a small dialogue window where the NPC introduces itself (a boss also names the team
it fights with) before the player starts the fight; NPCs with their own lines are entries of one editable data file.

## Requirements
- R1: A click on the ready NPC duel icon opens the dialogue window (portrait, name, page text, page count) instead of
  starting the duel at once.
- R2: The window shows the dialogue's pages one after another (Next); the last page offers the player's replies:
  fight (starts the duel through `NpcDuelButton.Start`, closes the window) and leave (closes it). Escape and the close
  button leave; entering combat closes it.
- R3: The lines come from `Core/Data/NpcDialogueData.lua`: an entry per npc id with one or more dialogues (picked by a
  seed that changes with each meeting), optional reply texts and optional lines after the duel (NPC won / NPC lost).
  NPCs without an entry get a generic dialogue of their tier (normal, elite, rare, boss).
- R4: Placeholders `{name}`, `{player}`, `{team}`, `{count}`, `{level}` are filled from the NPC, my character and the
  NPC's duel team (a boss's own lead is not part of `{team}`); names are escaped.
- R5: After an NPC duel ends with a winner, one chat line "<NPC> says: <line>" when the entry has a line for it.
- R6: `NpcDialogue.Check(data)` lists every problem of the data file (unknown placeholder, too long page or reply,
  empty dialogue, a `|`, a bad npc id); the offline suite fails on any. Dev data: Lady Sylvanas Windrunner (10181) and
  Archimonde (17968).
- R7: `/ggd npcdialog [npc id]` opens the window for an id of the data file (or my target) without the NPC nearby,
  and with no argument lists the ids with own lines.
- R8: A skill `guildgames-new-npc-dialogue` describes how to add or change an NPC's lines (id lookup, data shape,
  limits, test, preview).
- R9: Dialogue text is English only (data, not `Text[...]`); the window's chrome (tooltips, "says") is localized.

## Non-goals
- No branching dialogue trees, no conditions, no quests: pages and two replies.
- No German dialogue texts yet (the data shape leaves room for a per-language table later).
- No dialogue for guild member duels.
- No voice or sound beyond the existing UI click.

## Design
- Files touched:
  - `Core/Data/NpcDialogueData.lua` (new): `addon.NpcDialogueData = { GENERIC = { normal|elite|rare|boss = { dialogue... } },
    NPCS = { [npcID] = entry } }`. Dialogue: `{ "page", "page", ... }`. Entry: `{ name = "..." (for people and
    the preview), class = "worldboss" (preview only), dialogues = { dialogue... }, fight = "...", leave = "...",
    won = { "..." }, lost = { "..." } }` (`won`: the NPC won; `lost`: the NPC lost).
  - `Core/Minigames/NpcDialogue.lua` (new, pure): limits, `Entry`, `Pick`, `Values`, `Fill`, `Build`, `AfterLine`,
    `JoinNames`, `Check`.
  - `UI/NpcDialogueView.lua` (new): the window from a pure `Layout`; `Open(npc)`, `Next`, `Reply("fight"|"leave")`.
  - `UI/DuelInvite.lua`: an NPC click opens the window. `UI/NpcDuelButton.lua`: after-duel chat line.
  - `UI/DuelDev.lua`: `/ggd npcdialog`. `GuildGames.toc`, `tests/run.lua`: the new files.
  - `Locales/deDE.lua`: the chrome strings.
  - `.claude/skills/guildgames-new-npc-dialogue/SKILL.md` (new).
- Data shape change: none stored (the seed uses the stored meeting count).
- Message shape change: none.
- Pure logic lives in: `NpcDialogue`; the window only shows `NpcDialogue.Build`'s pages.

## Tasks
- [x] T1 (S): data file with generic dialogues per tier, Sylvanas and Archimonde. Verify: Check test.
- [x] T2 (M): `NpcDialogue` pure module. Verify: `tests/test_npc_dialogue.lua`.
- [x] T3 (M): `NpcDialogueView` window + layout + click path. Verify: test_load layout and flow tests.
- [x] T4 (S): after-duel line. Verify: test_npc_dialogue.
- [x] T5 (S): `/ggd npcdialog`. Verify: test_load.
- [x] T6 (S): skill file. Verify: read.
- [x] T7 (S): deDE, README, CHANGELOG, doc.md, deploy.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: an NPC name with `|` or a `{team}` filled with escaped creature names -> no broken colour codes. Pinned by: T2.
2. RF2: a placeholder that is unknown or misspelled (`{teem}`) -> Check reports it; Fill leaves it visible, never errors. Pinned by: T2.
3. RF3: a boss whose team is only itself / an empty team -> `{team}` reads "no one", `{count}` 0, no error. Pinned by: T2.
4. RF4: the window is open and the player enters combat, or the target moves away -> the window closes / Fight
   prints the refusal (Start re-checks). Pinned by: T3.
5. RF5: the longest page and reply fit their fixed rectangles (character limits + layout test). Pinned by: T1, T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, nothing is sent.
- [x] Stored data: none new; the variant seed reads the stored meeting count.
- [x] Trust model: NPC and creature names come from the client: escaped before display; data text may not hold `|` (Check).
- [x] Localization: dialogue English only (R9, user decision); chrome through `Text[...]` with deDE.
- [x] Load order: the data file before `NpcDialogue.lua` (after `NpcDuels.lua`); the view after `NpcDuelButton.lua`.
- [x] Packaging: new files inside the addon folder, shipped like the others; `features/` stays dev-only.
- [x] UI layout: pure `NpcDialogueView.Layout`, overlap test; page text is the one multi-line box (fixed rectangle, the
  data's character limit keeps it inside); next/close are icons with tooltips; the replies are text (they are the content).
- [x] 3D models: `PetView.Portrait` with the portrait preset, area "dialogue".
- [x] Tests: `tests/test_npc_dialogue.lua` (Check, Fill, Pick, Build, AfterLine, adversarial names), test_load (layout, flow, dev command).
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: Dialogue only in English for now (user). Data keyed by npc id in one editable file, with a skill for
  adding entries (user). Dev data: Sylvanas and an Archimonde entry (user); later entries come after data collection.
- 2026-12-11: Every NPC gets a dialogue (generic by tier when no entry), so the click always goes through the window
  (consistent flow; assumption, the user can ask for "only special NPCs").
- 2026-12-11: The variant is picked from npc id + the meeting count, so it changes per meeting and is testable.
- 2026-12-11: Page text is a multi-line box (ui-rules says one line per text box): the dialogue is the content; a
  character limit per page (Check) keeps it inside its fixed rectangle.

## Open questions
- Which NPCs get own lines next (needs: user, after data collection).
