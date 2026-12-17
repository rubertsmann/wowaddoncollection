# 143 Player duels inside dungeons: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Guild members can start a companion duel with each other inside a dungeon, at any distance.

## Requirements
- R1: In a 5-player dungeon (`instance type "party"`), the duel invite button shows for a targeted guild member; the
  "instance" gate (`DuelSession.CanInvite`, `Core/Minigames/DuelSession.lua:316`) only hides it in raids,
  battlegrounds and arenas.
- R2: In a dungeon the range gate is skipped: the button is never grey for "range" there (anywhere in the instance).
- R3: The receiving side accepts an invite in a dungeon (no instance or range refusal on that side either).
- R4: The other gates stay: guild member, online, same version, both have a companion, no running duel; combat: end or
  pause (feature 140).
- R5: Messages in a dungeon: a send refused with `AddOnMessageLockdown` (seen in the live journal, 2026-12-15, in a
  dungeon) is retried after combat and never counts as the other side leaving.
- R6: The opponent's client does not wait for that message: when the opponent is in my group and the client shows
  them in combat, my client pauses their side (a duel that pauses) or ends the duel "combat" (one that does not),
  as their own client does.

## Non-goals
- Duels in raids, battlegrounds, arenas. Range changes outside instances (the 28-yard rule stays in the open world).
  An invite without a target (from the party frame); can follow as its own feature.

## Design
- `Core/Minigames/DuelSession.lua` (changed, pure): `CanInvite` fact `inInstance` (boolean) replaced by `instance`
  (the instance type string, nil while loading = open world); "party" passes the instance gate and skips the range
  gate; every other type but "none" hides the button. `Session:Resume` records `resumedAt[side]`.
- `UI/DuelInvite.lua` (changed): passes `Api.InInstance()` as `instance`.
- Receive side: no change needed (T1: `DuelRemote` `_onInvite` and `UI/DuelPrompt.lua` have no instance or range check).
- `libguildsync/LibGuildSync/Channel.lua` (changed, MINOR 11): option `holdOnLockdown` (message types); a chunk refused
  with AddOnMessageLockdown stays first and is tried again (the pump stops for the tick, as for a throttle) until
  `LOCKDOWN_HOLD_SECONDS` (300, = the duel's pause limit) after it was queued, then fails as before.
- `Core/Net/Communication.lua` (changed): `holdOnLockdown = { DUEL = true }`.
- `Core/Game/Api.lua` (changed): `Api.GroupMemberInCombat(name)` (party1-4 or raid1-40 by canonical name; nil when
  not in my group or hidden).
- `Core/Game/Duels.lua` (changed): `Duels.WatchOpponent(session, now)` in the 1 s duel tick (pick or fight only): the
  remote opponent in combat by the group read and their side not paused -> `Pause` (resume only by their `rs`) or
  `Duels.End("combat")`; skipped for 5 s after their side resumed (the group read can lag the fight's end).
- Data/message shape change: none.

## Tasks
- [x] T1 (S): find every instance/range check on both sides (invite, accept, prompt). Verify: READ-ONLY list in log.
- [x] T2 (S): CanInvite rule. Verify: tests (party: shown, far: not grey; raid/pvp: hidden; open world far: grey).
- [x] T3 (S): DuelInvite + receive side. Verify: test_load smoke.
- [ ] T4: two guild members in one dungeon, far apart, duel start to end. Verify: MULTI-CLIENT.
- [x] T6 (M): the lockdown hold in LibGuildSync and the opponent's combat from the group (R5, R6). Verify:
  tests/test_channel.lua (library), tests/test_duel_pause.lua.
- [x] T5 (S): README, CHANGELOG. Verify: suite green.

## Review Focus
1. RF1: `InInstance()` nil (loading) -> treated as open world, button not shown wrongly. Pinned by: T2
2. RF2: send lockdown during the duel in a dungeon -> no loss by "left". Pinned by: T4 (shared with 140 T3)
3. RF3: the two players in different dungeon instances (same dungeon name) -> still allowed (only messages matter). Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged (same messages, new place).
- [x] Stored data: none.
- [x] Trust model: unchanged (guild-only DUEL, seat checks).
- [x] Localization: none new (the "range" tooltip just does not appear in dungeons).
- [x] Load order: unchanged.
- [x] Packaging: unchanged (LibGuildSync is embedded as before; MINOR 11 needs no TOC change).
- [x] UI layout: n/a (existing button).
- [x] 3D models: n/a.
- [x] Tests: in tests/test_duel_session.lua (or the current CanInvite test file).
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions
- 2026-12-16: "remove the limit" = no instance gate and no range gate in dungeons; the open world keeps 28 yards.
- 2026-12-16: built on the proposed answer (dungeons only, raids stay closed); the user validates all features at the
  end of the chain, so the open question stays for QA.
- 2026-12-16: R5 in the library as an opt-in (`holdOnLockdown`), not for every message: ProfessionShare keeps today's
  behaviour; a held chunk stops the shared pump while the lockdown lasts (every send fails then anyway).
- 2026-12-16: R6 added (DEVIATION in log.md): the retry alone comes too late when the fight lasts longer than the
  opponent's turn timer plus grace (at most 75 s); the group read pauses their side at once. It never resumes by
  itself: only their `rs` does (or the 10 s state repeat's correction).

## Open questions
- Raids too, or dungeons only (proposed)? (needs: user)
