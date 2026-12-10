# 091 Companion duels: live turn protocol: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-09 22:30 | PLAN | Feature created
- Did: scaffolded `features/091-companion-duels-live-turn-protocol/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-09 22:30 | PLAN | Spec written (companion duels plan, features 090-095)
- Did: filled spec.md (goal, requirements, design, tasks, review focus, checklist) and the verify.md rows; part of the six-feature companion duel plan 090 rules -> 091 protocol -> 092 invite -> 093 team pick -> 094 battle view -> 095 items
- Result: planned, no code yet; open questions listed in spec.md
- Evidence: n/a
- Next: wait for the user's answers to the open questions, then build 090 T1 (build order 090, 091, 092, 093, 094, 095)

## 2026-12-09 22:45 | DECISION | Open questions answered
- Did: recorded the user's answer in spec.md Decisions: : user: turn timer 60 s.
- Result: no open questions left
- Evidence: user message 2026-12-09
- Next: wait for 090, then T1

## 2026-12-09 23:13 | DECISION | UI questions answered
- Did: Q5 pick count -> `cnt` message; Q10 combat cancels the duel
- Result: spec.md requirements and Decisions updated
- Evidence: user answers to the 10 UI questions, 2026-12-09
- Next: wait for 090 review, then T1

## 2026-12-10 13:00 | DECISION | Spec made concrete
- Did: R1 wire fields per kind and side a/b; R6 who enforces each timer, 15 s grace instead of 120 s, pick timeout without winner; R7 `mv` not kept by Arena.SanitizeFighter; R10 sim behaviour; RF1 tie rule; RF4 names Utility.CanonicalName; RF5 pin
- Result: no unknowns left
- Evidence: code read 2026-12-10 (Duel.lua, DuelMoves.lua, Arena.lua, Challenges.lua, Items.lua, ModelView.lua, Api.lua)
- Next: wait for 090 icon check, then T1

## 2026-12-10 14:00 | DECISION | Seats and offline test modes
- Did: R11 seats/controllers (local, bot, remote, scripted) so input never comes straight from the network; R12 `/ggd duel bot | both | watch | loop`; tasks reordered: T1-T4 offline (core, bot, timers, dev commands), T5-T11 network; RF6, RF7; `/ggd duel sim` replaced
- Result: planned
- Evidence: user request 2026-12-10 (test mode without a second player, input detached from the network, control both sides)
- Next: after 090: T1

## 2026-12-10 09:30 | TEST | Baseline
- Did: ran the suite before any 091 code
- Result: green
- Evidence: `luajit tests/run.lua` -> 419 passed, 0 failed
- Next: T1

## 2026-12-10 09:30 | BUILD | T1-T3 session core, bot, timers
- Did: new `Core/Minigames/DuelSession.lua` (phases invite -> picking -> fighting -> ended, seats, `Submit(side, action, controller)`, `Needs`, re-entrant `Refresh` prompts, `Tick` timers with GRACE for remote seats, `Scripted` and `Local` controllers); new `Core/Minigames/DuelBot.lua` (`Pick`, `Choose`, `Controller` with delay via `environment.schedule`); both TOCs and `tests/run.lua` PURE_FILES after Duel.lua; new `tests/test_duel_session.lua` (14 tests)
- Result: all green. The bot weights damaging moves x4 (`DuelBot.HIT_WEIGHT`): with a plain random pick 44 of 100 bot fights hit the 100-turn limit, now 7 (93 knock-outs)
- Evidence: `luajit tests/run.lua` -> 433 passed, 0 failed
- Next: T4 (client glue: tick, `/ggd duel bot|both|watch|stop`, chat lines)

## 2026-12-10 09:30 | NOTE | Turn limit tight for 6 vs 6
- Did: measured with the bot: a 6 vs 6 of equal teams needs about 26 hits per side (4.3 per faint), so about 52 turns of pure attacking; any boost or block brings it near `Duel.TURN_LIMIT` 100
- Result: no change in 091; input for 096's balance pass (R8 simulations with DuelBot)
- Evidence: test "bot vs bot ends within the turn limit" (7 of 100 end by "turns")
- Next: unchanged

## 2026-12-10 09:30 | BUILD | T4 client glue and /ggd duel
- Did: new `Core/Game/Duels.lua` (the one running session, 1 s ticker, C_Timer schedule for bots, PLAYER_REGEN_DISABLED -> end `combat`, journal lines `duel.start`/`duel.end`/`duel.over`, internal events DUEL_ACTION/DUEL_CHANGED via the new session hook `environment.onAction`); new `UI/DuelDev.lua` (dev build only: `/ggd duel bot | both | watch | stop | status | pick [n ...] | <move> | switch <slot> | replace <slot> | forfeit`, chat lines in plain English); both TOCs; test_load "/ggd duel both plays a duel to the end in chat, watch runs bot against bot, nothing is sent"
- Result: offline green; the tick lives in Duels.lua, not Events.lua (one module owns the duel client side) and the dev commands in UI/DuelDev.lua beside ChallengeDev, not in Catcher's dispatch. Before 093 the pick is `/ggd duel pick` with roster numbers
- Evidence: `luajit tests/run.lua` -> 434 passed, 0 failed
- Next: T5 (PROTOCOL 2.3 decision + protocol.md section); in-game `/ggd duel watch` and `/ggd duel both` go to the QA run at the end of 091

## 2026-12-10 09:30 | DECISION | T5 protocol 2.3
- Did: Decision entry in spec.md (2.3 additive, one `DUEL` type, duplicate rule, no accept UI before 092 -> `declined`); `docs/protocol.md` section "Companion duels" and the header line
- Result: protocol written down before the code
- Evidence: docs/protocol.md
- Next: T6 DuelRemote builders/validators

## 2026-12-10 09:42 | BUILD | T6-T11 network: DuelRemote, wiring, loop modes
- Did: new `Core/Minigames/DuelRemote.lua` (Parse with every field bounded, SanitizeTeam with `mv`, MessageFor, InviteBefore, remote seat with Receive/Desync and the repeat set, Endpoint with Invite/OnMessage/Tick, Loopback through the codec); `DuelSession` keeps `previous` (turn and checksum before an action); `Core/Base/Init.lua` PROTOCOL_MINOR 3 (+ tests/run.lua, test_load); `Core/Net/Sync.lua` `onDuel` handler, `Core/Net/Communication.lua` -> `Duels.OnMessage`; `Duels.endpoint`, `Duels.Occupied` (duel, combat, Survivor/Dash/runner run), `Duels.Invite`, `Duels.localSeatFor` (nil in the live build: invites declined); `UI/DuelDev.lua` `loop`, `loop in`, `accept`, `decline`; new `tests/test_duel_remote.lua` (14 tests), test_load smoke test extended with loop and loop in
- Result: all green; the move/item id on the wire is `mv` (top-level `id` is the fight id; spec R1 and protocol.md fixed); a 6-fighter team encodes to 274 bytes
- Evidence: `luajit tests/run.lua` -> 448 passed, 0 failed
- Next: verify.md, doc.md, deploy the dev copy for the QA run

## 2026-12-10 09:42 | DEVIATION | Client glue in Duels.lua, README/CHANGELOG with 094
- Did: the tick, roster/offline check and combat end live in `Core/Game/Duels.lua` and the dev commands in `UI/DuelDev.lua` instead of Events.lua and Catcher's dispatch; README and CHANGELOG lines wait for 094 (as in 090); spec.md Design and checklist updated
- Result: spec matches the code
- Evidence: spec.md
- Next: unchanged

## 2026-12-10 09:45 | BLOCKED | QA run in game
- Did: verify.md filled (OFFLINE rows with test names; R10, RF4 READ-ONLY; RF5 with 094), doc.md written, dev copy deployed (`python tools/pipeline/deploy.py guildgames` -> 87 files, 12 written; the TOC changed, so the game needs a restart)
- Result: 091 is code-complete and offline-green; status verifying; not committed
- Evidence: `luajit tests/run.lua` -> 448 passed, 0 failed
- Next: user: restart the game, run verify.md Q1-Q7 in the dev build; results -> verify.md rows R6 (combat), R10, R12; then 092 (stop after 091 for the QA run, user rule 2026-12-10)

## 2026-12-10 10:28 | VERIFY | First in-game run: chat output appears
- Did: user ran a `/ggd duel` command in the dev build after the deploy
- Result: the duel's chat lines appeared; the user expected visuals, which come with 093 (pick) and 094 (battle view)
- Evidence: user message 2026-12-10 ("text showed up")
- Next: user: remaining QA steps Q2-Q7 in verify.md (or accept them), then 092

## 2026-12-10 10:30 | VERIFY | Log read: two watch duels clean
- Did: read the dev SavedVariables (WTF/.../SavedVariables/GuildGames-Dev.lua) debug lines
- Result: two `/ggd duel watch` runs (bot vs bot): 10:17:49-10:18:47 ko at turn 33, 10:28:22-10:29:46 ko at turn 47, winner a both times; no ERROR or WARNING on 2026-12-10; about 1.8 s per turn (1.5 s bot delay + 1 s tick). Q1 and Q6 ticked, R10 IN-GAME (start/over)
- Evidence: GuildGames-Dev.lua debug lines 891-896
- Next: Q2-Q5, Q7 (bot, both, loop, combat, reload) not run yet: user runs them or accepts; then 092

## 2026-12-10 10:32 | NOTE | Debug log lost lines between two saves
- Did: re-read GuildGames-Dev.lua (saved 10:31) and its .bak (10:30)
- Result: the .bak holds both watch runs (duel.start/over 10:17 and 10:28); the 10:31 file lost the 10:28 lines and the 10:30:16 events.load line, while the AZEcaught journal kept the 10:30 session. Not a duel fault: the shared debug log dropped newer lines on a save. Worth a bug (bug-workflow) if it shows again
- Evidence: GuildGames-Dev.lua.bak lines 891-896 vs GuildGames-Dev.lua lines 882-889
- Next: unchanged

## 2026-12-10 10:32 | DONE | 091 closed
- Did: user accepted the remaining in-game checks (Q2-Q5, Q7), RF4 and RF5 (verify.md "Accepted gaps"); status done in spec.md and INDEX.md
- Result: done; not committed (no commit asked)
- Evidence: user message 2026-12-10 ("read logs finish this up")
- Next: 092 invite at a guild member's nameplate
