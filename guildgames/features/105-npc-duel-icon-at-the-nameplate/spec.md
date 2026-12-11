# 105 NPC duel icon at the nameplate: spec

- Status: done
- Created: 2026-12-11
- Target version: 1.6.0 (unreleased, with 103/104)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Challenge an NPC the same way as a guild member: target it, and the crossed-swords icon appears right of its
nameplate (or the target frame), greyed with a badge when too far away; the button on the dialog window goes away.

## Requirements
- R1 Who: the icon shows for a targeted NPC creature (an NPC id, not a player, not a pet) that I cannot attack, alive,
  outside instances, while no duel of mine is open. Attackable, unknown-attackable, dead or instance: hidden.
- R2 Where: exactly like the player icon (`UI/DuelInvite.lua`): right of the target's nameplate, else right of the
  target frame; same size, same badge corner, refreshed on target/plate/combat events and every 0.5 s.
- R3 Greyed with a badge (tooltip says why): out of range (~28 yd, `CheckInteractDistance` 4, read out of combat
  only), combat (me or it), no companion, a duel or a game running, no creatures for a team.
- R4 Tooltip: "Companion duel with {name}" + today's lines (`NpcDuelButton.TooltipLines`: tier, team, record,
  reward, trophy, the reason).
- R5 Click on a ready icon starts the NPC duel (`Duels.StartNpc`), as the dialog button did; a refusal prints its line.
- R6 "Found" (`NpcDuels.NoteFound`) counts once per NPC when the icon first shows for it in range (today: on dialog open).
- R7 The dialog-window button is removed (no button on gossip/quest/vendor/trainer windows any more).
- R9 Toggle, like the rope icon: "NPC duel icon: on/off" in Options > AddOns > GuildGames AZEcaught > Companion
  duels and `/gg caught duelicon on|off` (account-wide `db.ui.duels.npcIcon`, absent = on). Off: no icon on NPCs;
  the player duel icon is not affected.
- R8 Offline tests: the rule table (every hidden/grey reason, ready), the target read on the stub client, the icon
  shown/greyed/hidden on a stubbed target, click starts the duel, found counted once.

## Non-goals
- No hostile or neutral-attackable mobs, no instance bosses (user decision below).
- No change to player duel invites, NPC teams, rewards or the duel itself.

## Design
- `Core/Minigames/NpcDuels.lua` (changed): `NpcDuels.CanChallenge(facts)` -> `"hidden"|"grey"|"ready", reason`
  (pure, like `DuelSession.CanInvite`); reasons hidden: `npc`, `hostile`, `dead`, `instance`, `open`;
  grey: `combat`, `range`, `companion`, `busy`, `team`.
- `Core/Game/Api.lua` (changed): `Api.NpcInfo(unit)` (today's `DialogNpc` body for any unit; `DialogNpc` removed) and `Api.TargetNpcFacts(meInCombat)` -> `{ npc, hostile, dead, inCombat, inRange }`.
- `UI/DuelInvite.lua` (changed): one button for both: a player target takes the player path, an NPC target the NPC
  path (`NpcDuels.CanChallenge`, NPC tooltip, click -> `Duels.StartNpc`). New badges `team` and `companion`
  (reuse `companions`), `busy` reuses the existing one.
- `UI/NpcDuelButton.lua` (changed): keeps `TooltipLines`, `RefusalText` (+ `range`) and the duel-end handler; the
  dialog frame code (`FRAMES`, `Layout`, `Update`, show/close events) is removed; adds `Facts`, `Target` (NPC read
  once per target), `Forget`, `FillTooltip`, `Start`. File name kept (TOC unchanged).
- `UI/DuelDev.lua`: `/ggd npcduel` uses `Api.NpcInfo("target")` instead of its own copy.
- Data shape change: none. Message shape change: none.

## Tasks
- [x] T1 (S): `NpcDuels.CanChallenge` + tests in `tests/test_npc_duels.lua`. Verify: every reason row.
- [x] T2 (S): `Api.NpcInfo(unit)`, `Api.TargetNpcFacts(meInCombat)`; DialogNpc/DuelDev use them. Verify: stub-client test.
- [x] T3 (M): DuelInvite NPC path (refresh, badge, tooltip, click, found once). Verify: test_load UI run.
- [x] T4 (S): remove the dialog button code; update the 101/104 test_load cases to the target path.
- [x] T6 (S): R9 toggle: `Duels.Settings().npcIcon`, options button, `/gg caught duelicon`, NPC path checks it. Verify: test_npc_duels + options load test.
- [x] T5 (S): deDE for any new line; README, CHANGELOG, doc.md, verify.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: attackable read is secret/nil -> hidden, never a duel button on a mob. Pinned by: T1
2. RF2: switching target from an NPC to a guild member (and back) -> the button swaps path, no stale NPC tooltip/click. Pinned by: T3
3. RF3: in combat the range read is blocked -> grey "combat", not "range". Pinned by: T1
4. RF4: re-targeting the same NPC every 0.5 s refresh -> "found" counted once, not per refresh. Pinned by: T3
5. RF5: NPC duel running -> icon hidden (open), no second duel from a click. Pinned by: T1/T3

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (NPC duels are local).
- [x] Stored data: additive `db.ui.duels.npcIcon` (absent = on; no migration, `Duels.Settings` normalizes it).
- [x] Trust model: n/a, no peer data; the NPC name is escaped as today.
- [x] Localization: reuses existing lines ("Too far away...", "Companion duel with {name}"); any new line gets deDE.
- [x] Load order: unchanged (NpcDuelButton before DuelInvite? check: DuelInvite only calls it at runtime).
- [x] Packaging: no new files.
- [x] UI layout: same rects as the player icon (`DuelInvite.Layout`, already overlap-tested).
- [x] 3D models: n/a.
- [x] Tests: T1, T3, T4.
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: replace the dialog-window button with the nameplate icon (user: "instead of having the fight flap").
- 2026-12-11: only NPCs I cannot attack (user picked "Non-attackable only"): same set as the dialog button, no mob
  joins a duel, 104's "no instance bosses" stays true.
- 2026-12-11: the NPC icon can be turned off like the rope icon (user); on/off only, no position/size steppers (it
  shares the player icon's place).
- 2026-12-11: one button module for players and NPCs (coding conventions: one helper per job).

## Open questions
- None.
