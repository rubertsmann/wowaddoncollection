# 101 NPC duels from the dialog window: spec

- Status: done (in-game QA run 2026-12-10; released in 1.5.0)
- Created: 2026-12-10
- Target version: 1.6.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Every friendly NPC I can talk to can be challenged to a companion duel from its dialog window; its team of
creatures and their abilities come from a seed of the NPC, its place and level, so it is the same team every time
and for everyone.

## Requirements
- R1: A Duel button (icon, tooltip) sits on every NPC dialog window: gossip, quest greeting, vendor, trainer. Shown
  only for an NPC (not a player or an object). Clickable when I have at least one companion and no duel, team pick,
  game run or combat is going on; otherwise dimmed with the reason in its tooltip.
- R2: The seed is `npc id : uiMapID : NPC level` (the npc id stands for the name, which differs by client language).
  Same seed -> same team, same order, same abilities, on every client of the same addon version.
- R3: The team: 1-6 creatures from the shipped creature library (100), count from the NPC level (about 1 + level / 12,
  at most 6), each at the NPC level -2..+1 (at least 1), normal classification preferred; elites/rares only on
  elite NPCs. Each with 4 abilities its creature type may learn, from the seed.
- R4: The button's tooltip shows the NPC's team before the fight: count, level range, creature icons by type, and
  whether I beat it today.
- R5: The fight runs on the duel engine against the bot (`DuelBot`) in the battle view: I pick my team as in a guild
  duel; the NPC fields its whole team in seed order. Closing the dialog window does not end the duel; combat does.
- R6: Rewards only once: the first win against an NPC (per character) gives every companion of my team arena XP
  (taking part + one knockout) and AzeCoin by NPC level (5 + level / 4, wallet kind "npcduel", note = npc id). Later
  wins and every loss pay nothing; a duel that ends without a winner (combat, abort) counts nothing.
- R7: Records in the creature library: the NPC's learned entry gets `duel = { f = found, l = lost, w = won }`
  (account-wide; found = dialog windows opened with it), shown in the button's tooltip; plus per character
  `caught.npcDuels[npc] = true` once its reward was paid.
- R8: AZEcaught > Collection has a third section "Duels": every NPC I fought (a win or a loss), newest fight first,
  with won : lost per row, its look, name, level and record in the preview, a tooltip with found / won / lost, the
  last duel and whether its reward is taken. The dialog NPC's look is read when its window opens.
- R9: Where each NPC was found (map and position, from my own position when its dialog opens; the newest sighting
  wins) shows in the Duels row tooltip and preview; "Show on map" opens the world map there and sets the game's map
  pin (tracked where the client can).
- R10: Each Collection section shows only its own actions: Caught the companion buttons (Rename, Make companion,
  Release), Duels "Show on map", Seen none.
- R11: The last duel against each NPC keeps both teams (its and mine: name, level, type, abilities, knocked out) in
  the NPC's library entry (`duel.last = { r, t, a, b }`, replaced by the next duel). Collection > Duels: "Duel teams"
  below "Show on map" opens a dialog over the panel with the result, its team on top, mine below, ability icons with
  their names on hover.

## Non-goals
- No duel with players' NPC pets or hostile NPCs.
- No NPC team growing over time; no NPC battle items.
- No sync: NPC duels are local (nothing sent to the guild).

## Design
- Files touched:
  - `Core/Minigames/NpcDuels.lua` (new, pure): seed, team (from `CreatureLibrary.Pool/Pick/Fighter`), rewards, records,
    refusals.
  - `UI/NpcDuelButton.lua` (new): the button on the dialog frames (GossipFrame, QuestFrame greeting, MerchantFrame,
    ClassTrainerFrame when loaded), tooltip, start.
  - `Core/Game/Api.lua` (changed: the dialog NPC's id, name, level, classification, uiMapID from unit "npc").
  - `Core/Game/Duels.lua` (changed: start an NPC duel: my local seat vs a bot seat with a fixed team; on the end,
    XP and coins).
  - `Core/Minigames/DuelBot.lua` (changed: `Controller` option `ordered` keeps the roster order).
  - `UI/DuelView.lua` (changed if needed: the NPC's name as the opponent).
  - TOCs, `Locales/deDE.lua`, `tests/run.lua`.
- Data shape change: `db.creatures.learned[npc].duel = { f, l, w }` (account-wide, sanitized with the learned part);
  `caught.npcDuels = { [npc] = true }` (rewards paid, per character), optional, sanitized.
- Message shape change: none.
- Pure logic lives in: `Core/Minigames/NpcDuels.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): `NpcDuels.Seed/Team` (R2, R3). Verify: tests/test_npc_duels.lua (same seed same team; level and count
  bounds; types' abilities; empty pool refused).
- [x] T2 (S): `DuelBot.Controller{ordered}`; a duel against the NPC team end to end offline. Verify: test.
- [x] T3 (M): rewards and records (R6, R7). Verify: test (first win pays once, second win and losses pay nothing,
  records count, no winner counts nothing, read-only).
- [x] T4 (M): the button on the four dialog windows, refusals, tooltip (R1, R4); Layout + overlap test. Verify:
  test_load; in game.
- [x] T5 (S): start and end through Duels (R5): battle view with the NPC name; combat ends it. Verify: in game.
- [x] T6 (S): `/ggd npcduel` dev (start against the target or a given npc id/map/level), deDE, docs.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the dialog window of an object or a player (no npc id) -> no button. T4
2. RF2: an NPC of level 1 or 60+, or a creature type no library creature has -> a team still forms (fallback to any
   type, levels clamped). T1
3. RF3: a second win against the same NPC -> no XP, no coins; the record counts it. T3
4. RF4: combat or a reload in the middle -> the duel ends without a result, nothing paid. T5
5. RF5: the dialog closes or the NPC walks away during the fight -> the duel goes on. T5

## Cross-cutting checklist (answer every line; "n/a" with a reason is fine)
- [x] Protocol: unchanged (local only).
- [x] Stored data: `learned[npc].duel` and `caught.npcDuels` new, optional, sanitized; no schema bump.
- [x] Trust model: n/a (no peer data); NPC names are client text, escaped for display.
- [x] Localization: button tooltip, refusals, reward lines in deDE; NPC and creature names client text.
- [x] Load order: NpcDuels after CreatureLibrary, DuelBot, Duels data; NpcDuelButton after DuelView.
- [x] Packaging: unchanged.
- [x] UI layout: the button's place on each frame from a Layout with an overlap test against the frames' close
  buttons and titles.
- [x] 3D models: the NPC team in the battle view through the existing duel view (ModelView).
- [x] Tests: tests/test_npc_duels.lua; test_load (button, refusals).
- [x] Docs: README, CHANGELOG, doc.md; guildgames-new-move skill (NPC teams use the catalog).

## Decisions (user answers and design choices, newest last)
- 2026-12-10: user: the button on every dialog window (gossip, quest greeting, vendor, trainer).
- 2026-12-10: user: NPC teams from the shipped library only (the same team for every guild member on a version).
- 2026-12-10: user: rewards XP and coins. claude: XP on every finished duel; coins on the first win per NPC per day,
  capped at 10 paid wins a day, so NPC duels cannot be farmed.
- 2026-12-10: claude: the seed uses the npc id instead of the name (names differ by client language).

- 2026-12-10: user: NPC duel results go into the library as a subsection found / lost / won; winning gives gold and
  XP only once (per NPC). claude: once per character (the wallet and the companions are per character); coins
  5 + level / 4 (no daily cap needed); the button sits outside the dialog window's right edge (never over the
  game's own buttons).

- 2026-12-10: claude: the team prefers library creatures within 10 levels of the NPC (normal ones for a normal
  NPC), falls back to the whole library; each creature fights at the NPC level -2..+1 and arena level
  1 + NPC level / 10. "Found" counts each dialog window opened with the NPC. XP of the first win: taking part + one
  knockout for every companion of my team. The ledger names the NPC from the library. Dev: `/ggd npcduel` (dialog
  NPC, target, or `<npc id> <level> [map]`).

- 2026-12-10: user (QA): the Collection was missing a list of the NPCs already fought: added as R8 (section
  "Duels"; the three section buttons are 94 px each).

- 2026-12-10: user (QA): "add also the location where the npc was found at and make a quick link to navigate to the
  map where it is located and mark it there" -> R9; "seen and duels shouldnt show release or use as pet" -> R10.

- 2026-12-10: user (QA): "track which team has been used on the npc - show a modal overlay dialog with a button below
  the on map" -> R11. Claude: the last duel's teams are kept (the NPC's team can change between addon versions), mine
  too in the same dialog; duels fought before this update have none until the next one.

## Open questions
- Balance of NPC teams against trained companions (arena level 1 + level / 10) is a first guess (needs: user QA).
