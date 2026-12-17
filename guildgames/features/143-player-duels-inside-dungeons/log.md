# 143 Player duels inside dungeons: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:07 | PLAN | Feature created
- Did: scaffolded `features/143-player-duels-inside-dungeons/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:11 | PLAN | Spec filled
- Did: goal, requirements, design (code read: files and lines named in spec.md), tasks, review focus, checklist
- Result: plan ready; split from one request of 10 GuildGames topics into features 139-148
- Evidence: spec.md
- Next: user answers the Open questions in spec.md, then T1

## 2026-12-16 14:36 | BUILD | T1 every instance and range check
- Did: read the duel code on both sides: `DuelSession.CanInvite` (instance hides, range greys), `UI/DuelInvite.lua`
  (facts), `UI/NpcDuelButton.lua` / `NpcDuels.CanChallenge` (NPC duels, not this feature). Receive side:
  `DuelRemote` `_onInvite` and `UI/DuelPrompt.lua` check neither instance nor range.
- Result: only the inviter's button gates; R3 needs no code
- Evidence: grep of instance/range/InInstance in Core/Minigames, Core/Game, UI
- Next: T2 the CanInvite rule

## 2026-12-16 14:38 | DECISION | dungeons only
- Did: built on the proposed answer to the open question (raids stay closed), as for the earlier features of the chain
- Result: open question kept for the QA at the end of the chain
- Evidence: spec.md Decisions
- Next: T2

## 2026-12-16 14:40 | BUILD | T2 + T3 CanInvite in a dungeon
- Did: `Core/Minigames/DuelSession.lua` fact `instance` (type string) replaces `inInstance`; "party" skips the
  instance and range gates, other types hide; `UI/DuelInvite.lua` passes `Api.InInstance()`; tests in
  tests/test_duel_session.lua (raid, pvp, arena, scenario, party far, party with every other gate, nil = open world)
- Result: rule in place
- Evidence: see TEST below
- Next: R5

## 2026-12-16 14:42 | DEVIATION | R5 needs the library, and R6 added
- Did: LibGuildSync `Channel.SendChunk` drops a chunk the client refuses (only HELLO is re-sent later): a lost `pz`
  lets the opponent's client time my seat out as "left" (turn 60 s + 15 s grace). Retrying alone comes after the
  fight, which can be too late. Added R6: the opponent's client reads my combat from the group unit.
- Result: spec.md R6, Design, Decisions, T6 updated
- Evidence: libguildsync/LibGuildSync/Channel.lua SendChunk; Core/Minigames/DuelSession.lua Session:Tick ("left")
- Next: T6

## 2026-12-16 14:47 | BUILD | T6 lockdown hold and opponent combat
- Did: libguildsync `Channel.HoldsOnLockdown`, option `holdOnLockdown`, `LOCKDOWN_HOLD_SECONDS` 300, MINOR 11 (all
  files, tests/test_addon.lua pin); test in libguildsync/tests/test_channel.lua. GuildGames: Communication option
  `{ DUEL = true }`, `Api.GroupMemberInCombat`, `Duels.WatchOpponent` in the tick, `Session.resumedAt`; tests in
  tests/test_duel_pause.lua (loads Core/Game/Duels.lua) and tests/test_load.lua (button in party/raid/open world,
  group read, the option)
- Result: built
- Evidence: see TEST
- Next: test, mutations

## 2026-12-16 14:50 | TEST | suites and mutations
- Did: ran the three suites; mutations, each restored and checked by grep: no Pause in WatchOpponent; quiet 0 s;
  no library hold; range rule without the dungeon test
- Result: all green; every mutation failed its test (test_duel_pause x2, test_channel, test_duel_session + test_load)
- Evidence: guildgames `740 passed, 0 failed`; libguildsync `52 passed, 0 failed`; professionshare `661 passed, 0 failed`
- Next: deploy, docs

## 2026-12-16 14:50 | VERIFY | deployed
- Did: `python tools/pipeline/deploy.py guildgames`
- Result: `GuildGames-Dev: 121 files, 19 written, 0 removed`; no TOC change, /reload is enough
- Evidence: deploy output
- Next: docs

## 2026-12-16 14:51 | DOC | docs written
- Did: README (Companion duels: dungeons), CHANGELOG (Unreleased), libguildsync/CHANGELOG.md (MINOR 11), doc.md,
  verify.md (R1, R2, R4, R5, R6, RF1, RF3 OFFLINE; R3 READ-ONLY; RF2, T4 NOT-VERIFIED), INDEX verifying
- Result: status verifying
- Evidence: this folder
- Next: in-game checklist (verify.md, two members in one dungeon) at the end of the chain, answer the open question
  (raids too?), then done; next feature 144
