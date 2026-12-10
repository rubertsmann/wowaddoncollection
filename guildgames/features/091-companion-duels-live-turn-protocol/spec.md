# 091 Companion duels: live turn protocol: spec

- Status: done
- Created: 2026-12-09
- Target version: 1.5.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Depends on: 090. Used by: 092, 093, 094.

## Goal
Two guild members' clients run the same duel live: invite, accept, team exchange, one action per turn, end, with
every peer message checked by the 090 engine.

## Requirements
- R1: One new message type `DUEL {to, id, k, ...}` on GUILD (the only channel); every client but `to` ignores it.
  Kinds and fields (all short, fixed):
  - `inv` `ver` (my `addon.VERSION`); `acc`; `dec` `why` = `version` | `busy` | `declined`.
  - `cnt` `c` 0..6: how many I have picked so far; sent on change, at most one per second (the last value wins).
  - `team` `f` = 1..6 fighter snapshots in fighting order (arena snapshot fields + `mv` from 096 T7).
  - `act` `n` (the state's `turn` before), `a` = `move` | `switch` | `item`, `mv` (move/item id; `id` is the fight id) or
    `sl` (slot 1..6; an item may carry both), `h` (`Duel.Checksum` of the state before). Maps 1:1 to the engine action
    `{k = a, id = mv, slot = sl}`.
  - `rep` `n`, `sl`, `h`: the free replacement after a faint (engine `replace`); in the replace phase both sides may
    send one, in any order.
  - `end` `why` = `forfeit` | `timeout` | `left` | `desync` | `abort` | `combat`. A forfeit is applied locally as the
    engine action `{k = "forfeit"}` on both clients; the other reasons end without the engine.
  Sides: the inviter is side `a`, the invited side `b`: `Duel.New(teamOfInviter, teamOfInvited, id)` (the seed comes
  from the id, so both clients build the same state).
- R2: Fight id `<inviter>#<server time>`, validated like the arena id. The invite counts only from the inviter named
  in the id and only for 30 s.
- R3: Same version required: an invite whose `ver` differs from mine is declined with `why = "version"` (the arena rule).
- R4: One duel at a time per client; an invite while busy (duel, team pick, Survivor run, combat) is declined with `busy`.
- R5: A peer action is applied through `Duel.Apply`; an illegal action, a wrong turn number or a checksum that does
  not match my state ends the duel as `desync` for both (no winner, one notice).
- R6: Timers: invite 30 s, team pick 90 s, turn 60 s, replacement 30 s. Each timer is enforced by the client whose
  timer it is: at 0 it sends `end` `timeout` itself. Turn and replacement timeout: that side loses. Pick timeout: the
  duel ends with no winner (no fight has started). An invite nobody answers expires on both sides without a message
  (`expired`, local). The waiting client gives the opponent the timer + 15 s grace; still nothing (or the opponent
  goes offline / leaves the guild roster) -> the duel is void (`left`, no winner) and later messages for it are dropped. A `/reload` mid-duel ends it (the state is not saved) and the
  other side sees `left`. Entering combat during the pick or the fight ends the duel without a winner: my client
  sends `end` with `combat`.
- R7: Teams are sent once, on Confirm in the pick (093), and are validated with `Arena.SanitizeFighter` per entry (1..6
  entries, no `nil` holes; one bad entry drops the team and ends the duel as `desync`). `Arena.SanitizeFighter` does not
  keep `mv`: `DuelSession` checks `mv` itself (096 T7; absent = the base moves). The opponent's team is never shown as a
  list; each companion appears when it enters the fight (093 R1, 094). The fight starts when both teams are in.
- R8: Sends stay within the shared LibGuildSync budget: at most one message per action, team snapshot <= 2 KB encoded.
- R9: `PROTOCOL_MINOR` 2 -> 3 (additive: older peers drop the unknown type); `docs/protocol.md` section "Companion duels".
- R10: Local journal lines for invite/start/end (no peer text unescaped).
- R11: Input is detached from the network. The session core (`DuelSession`) never reads or sends messages itself: each
  side is a seat with a controller, and every action, from any controller, goes through `session:Submit(side, action)`
  -> `Duel.Apply`. Controllers:
  - `local`: my UI (093 pick, 094 menu) calls `Submit`; the session asks it via `controller:Prompt(session, side, need)`
    (`need` = `accept` | `pick` | `turn` | `replace`) and tells every seat each accepted action through
    `controller:Observe(session, side, action, events)` (`side` = who acted; an end is the action `{k = "end", why}`).
  - `bot`: `DuelBot` (pure) answers `Prompt` after a delay (default 1.5 s, 0 in tests): `DuelBot.Pick(roster, count,
    random)` and `DuelBot.Choose(state, side, random)` (a usable move, preferring damage while the target is low, a switch
    when its active one is below 20% and a healthier member waits, else a random usable move; `random` = `Duel.Random`).
  - `remote`: the only network piece (`DuelRemote`): incoming `DUEL` messages are validated, then `Submit`ted for its
    side; `Observe` of the other seat's actions builds the outgoing `act`/`rep`/`team`/`cnt`/`end`.
  - `scripted` (tests only): a list of actions played in order.
  Timers live in the core and work the same for every controller (a bot or local seat can time out too).
- R12: Test modes (dev build, `/ggd duel ...`), all without a second player:
  - `bot`: me (local) vs a bot; no network at all. The bot's team: `DuelBot.Pick` from copies of my own roster
    (up to 6), named "Bot".
  - `both`: I control both sides (local + local): the pick runs twice (side A, then side B), the battle view keeps
    side A at the bottom and its banner says which side I am playing for this turn (094 R10).
  - `watch`: bot vs bot at normal speed (to watch animations and balance).
  - `loop` / `loop in`: local vs remote over an in-memory loopback transport whose other end is a bot seat: the real
    message builders, validators, checksums and the 092 invite prompt (`loop in` = the bot invites me), with no guild.
  The pure test suite uses the same seats: bot vs bot and scripted vs scripted to the end, and remote vs remote over
  the loopback (both sides must end with the same state).

## Non-goals
- Practice fights against the bot for players (the test modes stay in the dev build; could become a feature later).
- Spectators, rematch button, saving a duel across reloads, any record section (no board, no W/L tracking).

## Design
- Files touched:
  - `Core/Minigames/DuelSession.lua` (new, pure): the session state machine (`idle -> invited/inviting -> picking ->
    fighting -> ended`), two seats, `Submit`, timers driven by a `now` parameter; environment: `now`, `onChange`,
    `schedule(delay, fn)` (a bot's delay). No messages here.
  - `Core/Minigames/DuelBot.lua` (new, pure): `Pick`, `Choose` (R11); also used by 096's balance simulations.
  - `Core/Minigames/DuelRemote.lua` (new, pure): the `remote` controller: message builders and validators, `send` and
    `isOnline` via its own environment; `DuelRemote.Loopback()` pairs two in-memory ends (tests, `loop` mode).
  - `Core/Net/Sync.lua` (changed): `sync:AddHandler("DUEL", ...)` forwarding to `DuelSession.OnMessage`.
  - `Core/Base/Init.lua` (changed): `PROTOCOL_MINOR = 3`.
  - `Core/Game/Duels.lua` (new, client): the one running session, its 1 s ticker, C_Timer delays for bots, combat ends
    it, the endpoint on the guild channel (offline check through `Api.IsOnline`).
  - `UI/DuelDev.lua` (new, dev build only): `/ggd duel bot | both | watch | loop [in] | stop | status | accept | decline |
    pick | <move> | switch | replace | forfeit`.
  - `Core/Net/Communication.lua` (changed): `onDuel` -> `Duels.OnMessage`.
  - `docs/protocol.md`, `tests/test_duel_session.lua` (new), `tests/test_games_sync.lua` (unknown-type drop stays).
- Data shape change: none stored.
- Message shape change: new `DUEL` type (above); wire field names short and fixed.
- Pure logic lives in: `DuelSession`, `DuelBot`, `DuelRemote` (+ `Duel`); WoW calls only in `Core/Game/Api.lua`.

## Tasks
Offline first (T1-T4 need no protocol; 093 and 094 build on them before any message exists):
- [x] T1 (M): `DuelSession` core with seats, `Submit`, `scripted` and `local` controllers, pick/turn/replace prompts. Verify: test_duel_session "scripted vs scripted to the end", "submit for the wrong side refused", "replace prompt after a faint".
- [x] T2 (M): `DuelBot` (`Pick`, `Choose`) + `bot` controller with delay. Verify: "bot vs bot ends within the turn limit" (100 seeds), "bot never submits a refused action".
- [x] T3 (M): core timers (pick, turn, replace) for every controller. Verify: "turn timeout loses", "pick timeout without winner" (with a silent scripted seat).
- [x] T4 (S): tick in Events + `/ggd duel bot | both | watch | stop` (chat lines until 093/094 exist: turn, action, health). Verify: in-game `/ggd duel watch` runs to the end; `/ggd duel both` takes my input for both sides.
Network (the `remote` controller):
- [x] T5 (S): Decision entry PROTOCOL 2.3 + protocol.md draft before code.
- [x] T6 (M): `DuelRemote` builders/validators (every field bounded; unknown `k` dropped). Verify: "garbage messages" (wrong types, long strings, 7 fighters, `to` not me, id of someone else).
- [x] T7 (L): invite/accept/team/act/end over `DuelRemote.Loopback()`. Verify: "remote vs remote over the loopback" (same final state and winner on both).
- [x] T8 (M): leave/void handling and the grace timer. Verify: "invite expires", "silent opponent voids", "reload ends".
- [x] T9 (S): busy and version declines; desync detection. Verify: "busy", "version", "checksum mismatch ends as desync".
- [x] T10 (S): Sync handler; `/ggd duel loop | loop in`. Verify: in-game `/ggd duel loop` runs to the end.
- [x] T11 (S): size check of a 6-fighter team message. Verify: test "team message under 2 KB".

## Review Focus
1. RF1: both players invite each other at the same second -> exactly one duel: the invite with the lower id (server time,
   then canonical name) stays; the other inviter drops its own invite and gets the prompt. Pinned by: T7
2. RF2: a third member sends `act` with a valid id -> dropped (only the two names in the session count). Pinned by: T6
3. RF3: a duplicated or late `act` (same `n`) -> ignored, not applied twice. Pinned by: T7
4. RF4: the opponent's client is on another realm spelling of the name -> canonical names compared (`Utility.CanonicalName`, LibGuildSync). Pinned by: T6
5. RF5: the window is closed mid-duel -> the duel goes on (reopen shows it) unless the player forfeits. Pinned by: 094 T6 (R8)
6. RF6: a seat's controller submits for the other side or out of turn (a bug in a controller, a forged message) ->
   refused by `Submit` like any illegal action, never applied. Pinned by: T1
7. RF7: `both` mode never sends anything (no remote seat) and works with no guild. Pinned by: T4

## Cross-cutting checklist
- [x] Protocol: additive 2.3 (new message type; 2.2 peers drop it as unknown).
- [x] Stored data: none.
- [x] Trust model: only the two named players; every field bounded; actions validated by the engine; results are not trusted for anything (no rewards).
- [x] Localization: only ids and short reason codes on the wire.
- [x] Load order: DuelBot, DuelSession, DuelRemote after Duel (pure, PURE_FILES); Duels after ChallengeTracker (it reads Communication, AzeCaught, Arena at run time); DuelDev after ChallengeDev.
- [x] Packaging: n/a (existing globs).
- [x] Tests: test_duel_session.lua (14), test_duel_remote.lua (14), test_load duel smoke test.
- [x] Docs: protocol.md, doc.md; README and CHANGELOG with 094 (nothing playable before the battle view).

## Decisions
- 2026-12-09: lockstep: each client computes every turn itself from the shared seed and the actions; a checksum per action catches drift.
- 2026-12-09: idle side loses on timeout; a vanished opponent voids (default, no stakes either way).
- 2026-12-09: user: turn timer 60 s.

- 2026-12-09: user (UI questions): entering combat cancels the duel, no winner (`end` why `combat`).
- 2026-12-09: user (UI questions): the opponent's pick count is shown while picking: new kind `cnt` (count only, never which companions).
- 2026-12-10: user: a test mode without a second player, early in the plan, with input detached from the network, and
  a mode where I control both sides -> R11 seats/controllers, R12 modes `bot`, `both`, `watch`, `loop`; tasks reordered
  so T1-T4 run offline before the protocol (replaces the late `/ggd duel sim`).
- 2026-12-10: the invite is a session phase too (`invite`, need `accept` on side b, timer 30 s, run out -> `expired`);
  `Submit(side, action, controller)` refuses a controller that is not that side's seat (`seat`); Observe gets the
  session, the acting side, the action and the events (more than `state, events`: the remote seat needs the action).
- 2026-12-10: wire fields fixed (R1); inviter = side a; each client enforces its own timer and sends `end timeout`;
  the waiting side voids after timer + 15 s (replaces "120 s silence"); a pick timeout has no winner; sim modes (R10).

- 2026-12-10: PROTOCOL 2.2 -> 2.3, additive: one new message type `DUEL` (protocol.md "Companion duels"); 2.2 peers drop
  it as an unknown type, nothing else changes; `Store.SCHEMA` stays 4. A duplicate `act`/`rep` is recognised by its exact
  (`k`, `n`, `sl`, `h`) and ignored; any other turn/checksum mismatch is `desync`. A player's incoming invite with no
  accept UI yet (before 092) is declined with `declined`.

## Open questions
- none (answered 2026-12-09)
