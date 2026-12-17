# 140 Pause duels while a player fights: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:07 | PLAN | Feature created
- Did: scaffolded `features/140-pause-duels-while-a-player-fights/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:11 | PLAN | Spec filled
- Did: goal, requirements, design (code read: files and lines named in spec.md), tasks, review focus, checklist
- Result: plan ready; split from one request of 10 GuildGames topics into features 139-148
- Evidence: spec.md
- Next: user answers the Open questions in spec.md, then T1

## 2026-12-16 13:58 | DECISION | Open questions taken as proposed
- Did: default "pause", pause limit 300 s; option in `db.ui.duels.combat`; no send queue (LibGuildSync never reports a refused chunk to the caller) but an `o` field and a 10 s repeat
- Result: spec.md Decisions updated
- Evidence: spec.md
- Next: T2

## 2026-12-16 14:00 | BUILD | T2-T6 pause, messages, option, overlay, protocol
- Did: `Core/Minigames/DuelSession.lua` (Pause/Resume/PausedFor, frozen timers, PAUSE_LIMIT 300, "paused" refusal), `Core/Minigames/DuelRemote.lua` (pz/rs with `o`, inv.pz, SendState, 10 s repeat), `Core/Game/Duels.lua` (OnCombat, PLAYER_REGEN_ENABLED, PauseOnCombat, Start pause), `UI/DuelView.lua` (paused box from the layout, PauseLines, ring stands, no input), `UI/DuelPrompt.lua` (pause icon), `UI/DuelPick.lua` (paused refusal), `UI/AzeCaughtOptions.lua` (toggle), `UI/DuelDev.lua` (pauseOnCombat for the loop, `/ggd duel probe`), `Locales/deDE.lua` (12 strings), `Core/Base/Init.lua` + `docs/protocol.md` (2.5), README, CHANGELOG
- Result: new tests/test_duel_pause.lua (8 tests), test_load: paused UI test, paused states in the duel view overlap test, probe check, protocol 2.5
- Evidence: `luajit tests/run.lua` -> 736 passed, 0 failed (baseline 727)
- Next: verify

## 2026-12-16 14:06 | VERIFY | Offline rows and deploy
- Did: verify.md rows; `python tools/pipeline/deploy.py guildgames`
- Result: every R and RF row OFFLINE except T1 (probe) and T7 (two players), which need the game
- Evidence: `GuildGames-Dev: 121 files, 11 written, 0 removed`; no TOC change, `/reload` is enough
- Next: doc.md

## 2026-12-16 14:10 | DOC | doc.md, README, CHANGELOG, protocol
- Did: doc.md written; README duel paragraph, CHANGELOG Unreleased line, docs/protocol.md 2.5 (done in the build step); INDEX and spec status verifying
- Result: documented
- Evidence: doc.md
- Next: in-game checklist in verify.md (probe T1, NPC duel pause, option, German, two players T7) at the end of the feature chain (user QA run), then done
