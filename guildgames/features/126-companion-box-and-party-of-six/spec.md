# 126 Companion box and party of six: spec

- Status: verifying
- Created: 2026-12-12
- Target version: next GuildGames minor (unreleased)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | [box design rounds](design.md)

## Goal
The player carries a party of up to six companions. Every other catch waits in a box, which opens only at an innkeeper.
There the party is changed by drag and drop on a 3D portrait ring, and boxed companions can be released.

## Requirements
- R1: The party is the active list of 110 (`caught.activeIDs`, at most `AzeCaught.MAXIMUM_ACTIVE` = 6). Every roster
  companion that is not in the party is "in the box". A boxed companion is frozen exactly like a resting one in 110
  (needs, wounds, hearts, training stop). Nothing new happens to it in the box.
- R2: Migration: none is needed in the stored data. Today's active companions are the party and every resting
  companion is in the box. The first load after the update writes one journal line ("party n, box m") and shows a
  one-time chat hint that the box opens at an innkeeper.
- R3: The box opens only from an innkeeper's dialog (a second icon tab beside the 109 rest tab on the gossip frame).
  It is refused while a duel runs or in combat. It closes on combat, when a duel starts, when the gossip frame closes and when you
  walk away (GOSSIP_CLOSED), and with Escape.
- R4: The box view is a ring of round 3D portraits built on the dungeon ring body (`DungeonRing.NewBody`, shared
  portrait slots, no new model frames). The party is shown as 6 fixed slots, with an empty slot drawn as a socket.
  The box companions are shown in pages. The chosen design comes from the design rounds in [design.md](design.md).
- R5: Drag and drop. A box companion dropped on a party slot swaps with the companion in it (or fills an empty slot).
  A party companion dropped on the box goes into it. A party companion dropped on another party slot changes the
  party order (the carousel order of 110 R14). Swapping is free and has no cooldown. A drop that is not allowed snaps
  back with a short shake. A party of 0 is allowed.
- R6: Release. The box has a release drop zone, and right-clicking a portrait opens a menu (Release, Rename,
  Details). Both ask for confirmation with the name, level and rarity. A party companion can be released only from
  the box view as well. Release uses `AzeCaught.Release` (same rules as today).
- R7: Order in the box: an icon toggle cycles newest / level / rarity / type. The choice is saved in
  `db.ui.box.sort`. Positions in the box are not saved.
- R8: The Collection "Caught" list still lists every catch, read-only. Party rows keep the gold row highlight of the
  active list and box rows carry a box icon. The Activate, Release and Rename buttons are removed from it, with their slots gone in the
  layout. The hint text points to the innkeeper.
- R9: Only the party is shown or used by: the duel team pick (NPC, guild, dungeon duels), the innkeeper heal and its
  wound summary, the book shop and the abilities view, the minimal pet view and the big view carousel (110 already
  does this for the last two). Only the Collection list (R8) and the box show boxed companions.
- R10: New catch: with fewer than 6 in the party, the catch joins the party at once (the end of it). With a full
  party, it goes to the box and the catch message says so (an icon and a short line). This replaces 110 R10.
  Restore codes and dungeon boss catches follow the same rule.
- R11: Innkeeper healing heals every party companion to full health and also sets water, food, pet (affection) and
  sleep (energy) to 100 %. Boxed companions are not touched. Hearts, streaks and levels do not change.
- R12: The guild record, the weekly peak and the protocol stay as in 110 R11/R13 (the party is the active list).
- R14: No team pick in duels. When my seat gets the "pick" prompt (NPC, guild and dungeon boss duels), the team is
  the party in party order and is sent at once: first `count`, then `team`, the same messages as today. The pick
  window (`UI/DuelPick.lua`) does not open. In an NPC or dungeon duel, fainted party members are left out; wounded ones
  fight at their start health, as today. If no party member can fight, the duel is refused before it starts (the
  existing `NpcDuels.Refusal` "ready" reason, now counted over the party). An empty party is refused with a new
  reason, "noparty", whose text points to the innkeeper's box. The dev build's chat duels ("both sides" and the
  in-memory "loop") keep the pick window and the chat pick command.
- R13: The UI follows `docs/ui-rules.md`. The box layout comes from a pure function `Model.CompanionBoxLayout(partyCount,
  boxCount, page)`, with an overlap test at 0/1/6 party and 0/1/full page/many pages box. Text uses icons, tooltips and
  particles on a swap, release and drop (`UI/Animate.lua`).

## Non-goals
- No box capacity limit and no box upgrades (ROSTER_LIMIT stays the technical bound).
- No healing, need refill or training inside the box.
- No change to the duel engine, the needs rules or the 110 carousel itself.
- No protocol change and no guild view of anyone's box.
- No swapping outside an innkeeper. The dev commands (`/ggd`) may still activate a companion for tests.

## Design
- Data shape: unchanged. "In the box" means "in the roster but not in `activeIDs`". New UI setting
  `db.ui.box = { sort = "new"|"level"|"rarity"|"type" }` (sanitized, default "new"). New one-time flag
  `caught.boxHintShown`.
- `Core/Minigames/AzeCaught.lua` (changed): `Party()` (= ActiveList), `Boxed(sort)` (sorted list),
  `IsBoxed(uid)`, `MoveToParty(uid, slot, now)` (fill or swap, uses Activate/Rest internals), `MoveToBox(uid, now)`,
  `ReorderParty(uid, slot)`. Refusals: "readonly", "unknown", "full", "slot", "same", "boxed"; the window itself refuses in a duel or in
  combat. `recordCatch`
  and `Restore` follow R10. The migration journal line and the hint flag (R2).
- `Core/Minigames/Innkeeper.lua` / `Core/Minigames/Wounds.lua` (changed): `Innkeeper.RestParty(party, now)` heals the
  wounds and sets the four needs to 100 % (through the existing need setters, so zones and streaks update) (R11).
- `Core/View/Model.lua` (changed): `CompanionBoxLayout`, `BoxSort`, the portrait tooltip lines, and the caught-row
  party/box marker (R7, R8, R13).
- `UI/CompanionBox.lua` (new): the box window. Ring body from `DungeonRing.NewBody`, party sockets, box pages, drag
  with a cursor-following portrait ghost (`GetCursorPosition`, as `DungeonBrowser`), drop targets, release zone,
  right-click menu, confirm dialog, sort toggle.
- `UI/InnkeeperTab.lua` (changed): the second tab (box icon) and `Heal` -> `RestParty` on the party only (R3, R9, R11).
- `UI/AzeCaughtPanel.lua` (changed): Caught list read-only with markers. The button column and the confirm dialog for
  the Caught list go. The rename moves to the box menu (R8).
- `UI/TeamDialog.lua`, `UI/DuelPick.lua`, `Core/Game/Duels.lua`, `UI/NpcDuelButton.lua`, `UI/BookShopView.lua`,
  `UI/AbilitiesView.lua`, `UI/InnkeeperTab.lua`, `Core/Game/Catcher.lua`: `Roster()` -> `Party()` where R9 says so.
- `Locales/deDE.lua`: new strings (Box, Party, sent to the box, sort names, release confirm, innkeeper-only hint).
- `GuildGames.toc`: `UI/CompanionBox.lua` after `UI/DungeonRing.lua` (it uses its body) and before `UI/InnkeeperTab.lua`.
- Message shape: none.

## Tasks
- [x] T0 (M): box design rounds 1-4 in [design.md](design.md) plus HTML mockup page. The user picks one. Verify: the
  pick recorded under Decisions.
- [x] T1 (M): AzeCaught party/box API, R10 catch rule, R2 journal + hint (R1, R2, R5 rules, R10). Verify:
  test_companion_box "swap fills empty slot", "swap replaces", "reorder", "full party catch goes to box", "restore
  with full party", "busy refused", "catch waits keeps last", "readonly".
- [x] T2 (S): innkeeper rest: heal + needs 100 % for the party only (R11). Verify: test "rest party sets needs to
  100", "boxed untouched", "zones/streaks updated".
- [x] T3 (S): R9 call sites to `Party()`. Verify: tests for the duel pick, the innkeeper summary and the book shop
  with 6 party + 3 box.
- [x] T4 (M): `Model.CompanionBoxLayout` + sort + tooltip lines (R7, R13). Verify: overlap test at every state.
- [x] T5 (L): `UI/CompanionBox.lua`: ring, sockets, pages, drag ghost, drops, release zone, right-click menu,
  confirm, particles (R4, R5, R6). Verify: test_load builds it; in-game screenshots per state in `evidence/`.
- [x] T6 (S): innkeeper second tab + open/close rules (R3). Verify: test "refused in duel", "closes on GOSSIP_CLOSED".
- [x] T7 (S): Caught list read-only with markers, buttons gone (R8). Verify: layout overlap test, test_load.
- [x] T9 (M): auto team from the party in `DuelPick.OnPrompt` (R14). `Duels.MyFighters()` comes from `Party()`. The
  "noparty" refusal goes into the NPC duel button, the nameplate invite and the dungeon dialogue. Verify:
  test_companion_box "pick prompt submits party in order", "fainted left out in NPC duel", "all fainted refused",
  "empty party refused noparty", "guild duel sends count then team", "dev both-sides still opens the pick".
- [x] T8 (S): docs: README, CHANGELOG, doc.md, verify.md, skills that mention "Activate"/"Rest" in the Caught list.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: you drop a companion on a party slot while its training runs -> the training stops (110 rules) and the
   tooltip warns before the drop. Pinned by: T1, T5.
2. RF2: the shown companion goes into the box -> the next party member becomes shown, and the pet view and carousel
   update without an error. Party of 0 -> the pet view hides cleanly. Pinned by: T1.
3. RF3: the gossip frame closes mid-drag (walk away, combat) -> the drag ends, the ghost is removed, nothing moves.
   Pinned by: T5, T6.
4. RF4: a box with 200+ companions -> pages, no model frames beyond one page set. Sorting by level with equal
   levels is stable (uid). Pinned by: T4, T5.
5. RF5: a dungeon boss catch is waiting and the party is full -> the catch goes to the box. Releasing the last party
   companion never breaks a running dungeon run. Pinned by: T1.
6. RF6: a 1.9.x client loads the data after a downgrade -> same shape, so it sees the party as active and the box as
   resting. Pinned by: no shape change (T1 test "no new roster fields").
7. RF7: a guild duel against a 1.9.x member -> they still see their pick window. My side's team arrives at once, which
   their client already allows (the opponent may confirm first). Pinned by: T9 "guild duel sends count then team".

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged. The guild record keeps one `c` (110 R11). The auto team (R14) sends the existing `count` / `team` actions.
- [x] Stored data: no schema bump. Box = resting. New `db.ui.box.sort` (sanitized, unknown -> "new") and
  `caught.boxHintShown` (boolean). A downgrade ignores both.
- [x] Trust model: no peer data. Nicknames in the box are escaped as in the Caught list.
- [x] Localization: sort names, refusals and the hint go through `Text`. deDE strings in T5/T7.
- [x] Load order: `UI/CompanionBox.lua` after `UI/DungeonRing.lua`, before `UI/InnkeeperTab.lua`.
- [x] Packaging: new file under `UI/`, already shipped. `features/` stays ignored.
- [x] UI layout: `Model.CompanionBoxLayout` + overlap test (T4). Icons for sort, release, party/box markers. Particles on
  swap/release.
- [x] 3D models: portraits through `PetView.Portrait` via the dungeon ring body; `tests/test_model_view.lua` guards it.
- [x] Tests: `tests/test_companion_box.lua` (T1-T4), adversarial cases in Review Focus.
- [x] Docs: README, CHANGELOG, doc.md, verify.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-12: party = active list of 110. Box = every resting companion. Max 6. (user)
- 2026-12-12: box companions are frozen (needs, wounds, hearts). (user)
- 2026-12-12: the box opens only at an innkeeper. (user)
- 2026-12-12: swapping is free, with no cooldown. (user)
- 2026-12-12: a new catch joins the party when there is room, else the box. (user)
- 2026-12-12: party only for the duel team pick, innkeeper heal/wounds, book shop/abilities. All buttons go from the
  Caught view. (user)
- 2026-12-12: release with both a drag-to-release zone and a right-click menu, each with a confirm. (user)
- 2026-12-12: the Caught list keeps every catch, read-only, with party/box markers. (user)
- 2026-12-12: the box order is an icon sort toggle (newest/level/rarity/type), with no saved positions. (user)
- 2026-12-12: the box design rounds come as an HTML mockup page, 3-4 rounds. (user)
- 2026-12-12: innkeeper healing also sets water/food/pet/sleep to 100 % (party only). (user)
- 2026-12-12: no stored-data migration is needed: resting == box already. (design)
- 2026-12-12: duels skip the team pick: the whole party fights, in party order. (user)
- 2026-12-12: the lead fighter is party slot 1. It changes only by reordering in the box, at the innkeeper. (design, assumption)
- 2026-12-12: box design round 1 pick: variant B, a party belt on top and a box ring with the release gate in its centre. (user)
- 2026-12-12: round 2 of variant B is the final design; the user said "implement it" without asking for rounds 3-4. (assumption)
- 2026-12-13: the box window refuses only in a duel or in combat, not during a dungeon run: a dungeon run has no
  waiting state outside a duel, and the box opens only at an innkeeper anyway. (design)
- 2026-12-13: the party marker in the Caught list is the existing gold highlight of the active rows, not a new icon. (design)

## Open questions
- none (round 2 of variant B was taken as final when the user asked to implement).
