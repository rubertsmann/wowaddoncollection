# Companion duels: live turn protocol

Status: draft (in the dev build; players see duels with 092-094) | Since version: 1.5.0 (planned) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Runs one companion duel between two guild members' clients, from invite to end: accept, team pick, one action per
turn, free replacements after a faint, forfeit, timeouts. Both clients compute every turn themselves from the same
seed and actions, and a checksum per action catches any drift. Before the invite prompt (092) exists, the live build
declines every invite; the dev build answers them in chat.

## How to use
- UI: none yet (092 invite, 093 team pick, 094 battle view).
- Dev build commands (`/ggd duel ...`, chat output in English):

  | Command | What it does |
  |---|---|
  | `bot` | me (side A) against a bot that picks from copies of my companions |
  | `both` | I play both sides; each prompt names the side it asks |
  | `watch` | bot against bot at the bot's thinking time (1.5 s) |
  | `loop` / `loop in` | me against a bot over an in-memory guild channel (real messages, codec, checksums); `in`: the bot invites me |
  | `accept`, `decline` | answer an invite (also a real guild member's, in the dev build) |
  | `pick [n ...]` | my team by roster number (none: the first six) |
  | `attack`, `block`, `guard`, `focus` | a move |
  | `switch <slot>`, `replace <slot>`, `forfeit` | the other actions |
  | `stop`, `status` | end the running duel (`abort`), print the state |

## How it works
- Data (SavedVariables): nothing stored. A `/reload` ends the duel (the other side voids it as `left`).
- Messages: one new type `DUEL {to, id, k, ...}`, protocol 2.3 (additive): `docs/protocol.md` "Companion duels".
- Modules:

  | File | Job |
  |---|---|
  | `Core/Minigames/DuelSession.lua` | pure: phases invite -> picking -> fighting -> ended, two seats, `Submit`, prompts, timers |
  | `Core/Minigames/DuelBot.lua` | pure: the bot's pick and choice (damaging moves 4x as likely, finishes low targets, switches out below 20%) and its seat |
  | `Core/Minigames/DuelRemote.lua` | pure: message validation, the remote seat, the endpoint (invites, routing, declines, offline void), the loopback |
  | `Core/Game/Duels.lua` | client: the one running session, 1 s ticker, bot delays, combat ends it, the endpoint on the guild channel |
  | `UI/DuelDev.lua` | dev build only: the `/ggd duel` commands |
  | `Core/Net/Sync.lua`, `Core/Net/Communication.lua` | `DUEL` handed to `Duels.OnMessage` |

- Seats: every side is a controller (`local`, `bot`, `remote`, `scripted`); input never goes straight from the network
  into the engine: the remote seat validates, then submits like any other seat.
- Timers: invite 30 s, pick 90 s, turn 60 s, replacement 30 s; a remote seat gets 15 s more and then voids the duel.
- Journal: `duel.start`, `duel.invited`, `duel.end`, `duel.over`, `duel.desync`, `duel.left` (`/gg debug`); dropped
  messages at debug level (`duel.message`).

## Localization
Nothing new is shown to players yet. On the wire: ids and short reason codes only (`k`, `why`, move ids).

## Limits and known issues
- The live build declines every invite until the invite prompt (092) sets `Duels.localSeatFor`.
- A member who leaves the guild mid-duel is voided by the grace timer, not at once (the roster gives `nil`, not `false`).
- 6 vs 6 can reach the 100-turn limit when both sides boost a lot (7 of 100 bot fights); balance is 096's.

## Changelog line
- With 094 (nothing playable before the battle view).
