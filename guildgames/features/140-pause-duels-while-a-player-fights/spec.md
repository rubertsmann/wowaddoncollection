# 140 Pause duels while a player fights: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0 (protocol 2.5, additive)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
With the new option "In combat: pause duel", a companion duel pauses while either player is in combat and continues
when both are out of it, instead of ending without a winner.

## Requirements
- R1: Options > Duels gets a toggle "In combat: pause duel" / "In combat: end duel" (`db.ui.duels.combat` =
  `"pause"|"end"`, default `"pause"`).
- R2: Player duels: the invite carries the inviter's choice (`pz = 1`); the invite prompt shows a pause icon with a
  tooltip when it is on. Both clients apply the invite's rule, never their own option, so they cannot disagree.
- R3: I enter combat (pick or fight phase) -> my client sends `DUEL k = "pz"`; both clients freeze every timer (pick,
  turn, replacement), refuse actions and show a paused overlay (combat icon + tooltip "<name> is in combat").
- R4: I leave combat -> `k = "rs"`; the duel continues when no side is paused, with the time each timer had left.
- R5: Pause limit: a duel paused for more than `DUEL_PAUSE_LIMIT` (300 s) in total ends with `why = "combat"`, no winner.
- R6: A lost `pz`/`rs` must not cost the duel: while the duel is paused each client repeats its state every 10 s, and a
  `pz`/`rs` carries `o` (does the sender hold the receiver paused?), so a client with a wrong view answers at once with
  its own state; while any side is paused, no "left"/"timeout" end fires from a timer. A send the client refuses
  in combat (`AddOnMessageLockdown`, seen in the live journal 2026-12-15 in a dungeon) is covered the same way: the
  state goes out again after combat (`rs` on leaving) and every 10 s.
- R7: NPC, bot and dungeon boss duels (local) pause the same way under my option: bot thinking timers freeze.
- R8: Option "end" or an invite without `pz` -> today's behaviour (combat ends the duel).

## Non-goals
- Pausing Survivor, Survivor Dash or the runner. Pausing on anything but combat (dead, loading screen: unchanged).

## Design
- `Core/Minigames/DuelSession.lua` (changed, pure): `session:Pause(side, now)`, `session:Resume(side, now)`, frozen
  deadlines (remaining seconds kept while paused), total paused time, `ENDS.combat` on the limit.
- `Core/Minigames/DuelRemote.lua` (changed): `KINDS.pz`, `KINDS.rs`; validate `inv.pz` (0/1 only).
- `Core/Game/Duels.lua` (changed): `Duels.OnCombat(inCombat)` pauses my sides instead of ending when the duel's rule
  says so (pick or fight only; an invite still ends), `PLAYER_REGEN_ENABLED` resumes; `Duels.PauseOnCombat()`;
  `Duels.Start` takes `pause` (nil: my option, for NPC, bot and boss duels).
- `Core/Minigames/DuelRemote.lua`: `endpoint:SendState`, the 10 s repeat in `endpoint:Tick`, the `o` correction.
- `UI/DuelPick.lua`: a refused pick while paused says why. `UI/DuelDev.lua`: `/ggd duel probe on|off` (T1).
- `UI/DuelView.lua`, `UI/DuelPrompt.lua` (changed): paused overlay (layout rect, overlap test), pause icon in the prompt.
- `UI/AzeCaughtOptions.lua` (changed): the toggle in BuildDuels, third row (y - 90); the panel may need the scroll
  of feature 141 to reach it.
- `Core/Base/Init.lua`, `docs/protocol.md`: protocol 2.5.
- Message shape: additive `DUEL k = pz|rs`, optional `inv.pz`. Only same-version peers can duel (`Arena.SameVersion`),
  so a 2.4 peer never receives them; a 2.4 client drops unknown kinds (`DuelRemote` "kind").

## Tasks
- [x] T1 (S): probe: can a GUILD addon message be sent in combat in the open world and in a dungeon? Journal the result
  per send (`/ggd duel probe on`: own prefix, sends at combat start and 3 s later). Verify: in-game, two attempts
  each, evidence journal lines (built; the in-game run waits for the end-of-chain QA).
- [x] T2 (M): DuelSession pause/resume/limit. Verify: tests/test_duel_pause.lua.
- [x] T3 (M): DuelRemote kinds + validation, Duels combat handling, repeat, `o` correction (no queue: see Decisions). Verify: test_duel_pause (two
  simulated seats, dropped `rs`, refused send).
- [x] T4 (S): option toggle + prompt icon. Verify: test_load smoke.
- [x] T5 (M): paused overlay in DuelView with layout rect. Verify: layout overlap test, in-game screenshot.
- [x] T6 (S): protocol doc, Init version, CHANGELOG, README. Verify: suite green.
- [ ] T7: two-player check: aggro a mob mid-duel, leave combat, duel goes on. Verify: MULTI-CLIENT.

## Review Focus
1. RF1: both players enter combat, only one leaves -> still paused. Pinned by: T2
2. RF2: `rs` lost and no later message -> 10 s repeat resumes, or limit ends it; never a timeout loss. Pinned by: T3
3. RF3: combat starts during my own turn with 2 s left -> after resume I have 2 s, not 0 and not a full turn. Pinned by: T2
4. RF4: a forged `pz` from a third member -> dropped (`to`/seat check as every DUEL). Pinned by: T3
5. RF5: invitee's option differs from the inviter's -> both follow the invite. Pinned by: T3

## Cross-cutting checklist
- [x] Protocol: additive 2.5 (`pz`, `rs`, `inv.pz`); same-version gate already protects older peers.
- [x] Stored data: `db.ui.duels.combat` (new key, default on read); no schema bump.
- [x] Trust model: `pz`/`rs` only from the duel's other seat; `inv.pz` allow-listed 0/1.
- [x] Localization: option labels, overlay tooltip, prompt tooltip EN/DE.
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: paused overlay is its own layer over the scene, never over the HUD (ui-rules 1); test.
- [x] 3D models: n/a.
- [x] Tests: tests/test_duel_pause.lua, test_load (paused UI, layout, probe).
- [x] Docs: docs/protocol.md, README, CHANGELOG, doc.md.

## Decisions
- 2026-12-16: the inviter's option decides for the whole duel (one rule for both clients).
- 2026-12-16: default "pause" and limit 300 s, as proposed (the open questions; the user asked for features to be built
  and validated at the end of the chain, so the proposals were taken; change on request).
- 2026-12-16: no send queue. `Communication.Send` queues in LibGuildSync and never tells the caller that the client
  refused a chunk, so a duel-side queue cannot see a refusal. Instead every `pz`/`rs` carries `o` and paused clients
  repeat their state every 10 s, which also repairs a send refused in combat.
- 2026-12-16: the option lives in `db.ui.duels.combat` (beside `allow` and `npcIcon`, one settings table), not a new
  `db.ui.duelCombat`.
- 2026-12-16: while paused, my own seat's actions are refused ("paused") but a forfeit and an end go through; an action
  from the opponent's client is kept (it was taken before my `pz` arrived, refusing it would desync).
- 2026-12-16: the roster offline check still voids a paused duel ("left"): that is not a timer and not a lost message.
- 2026-12-16: the invite phase is not paused: combat during an invite still ends it (as before, invites in combat are
  declined as busy).
- 2026-12-16: the paused box hides while the give-up dialog is open (one dialog at a time); it sits between the two
  plates and never covers the HUD.

## Open questions
- none (the two earlier ones were answered with the proposals, see Decisions; the user may change them at QA)
