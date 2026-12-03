# 066 Guild-only sync: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-01 12:26 | PLAN | Feature created
- Did: scaffolded `features/066-guild-only-sync/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-01 12:26 | PLAN | spec written
- Did: spec.md: GuildGames switches to guild-only sync on the library option from professionshare 065; hard cut protocol 2.0, announcement, in-flight stakes at the cut, GAMES size measurement
- Result: 7 requirements, 7 tasks, 3 review focus items, 3 open questions
- Evidence: features/066-guild-only-sync/spec.md
- Next: wait for professionshare 065 (library option); user answers cut date and stake handling; then T1 measurement

## 2026-12-03 17:52 | DECISION | open questions decided with the plan defaults
- Did: asked the user once (cut announcement, stakes at the cut, status light); the user declined the question and said "continue"; took the recommended defaults: no announcement release, existing refund rules kept and pinned by a test, no status light in 066 (spec R5, R6, R7, Decisions)
- Result: no open question left; the defaults can be reversed before release
- Evidence: this conversation
- Next: T1 measurement

## 2026-12-03 17:52 | TEST | T1 GAMES record sizes on the live save file (R4)
- Did: a scratch script loads the live GuildGames saved variables and encodes every stored games record as a GAMES message with the real codec (counts only, no names printed)
- Result: 6 records, median 3 messages, largest 6, total 19 (distribution 1 1 3 4 4 6); under the 10-message limit, no record split. Size per message is the same after the cut; only the channel changes (one GUILD answer instead of one whisper per member behind)
- Evidence: `luajit gamesize.lua <save>` -> "records 6, messages median 3, largest 6, total 19"
- Next: T3

## 2026-12-03 17:52 | BUILD | T3 T5 guild-only, protocol 2.0, source test
- Did: Core/Net/Communication.lua `guildOnly = true`; Core/Net/Sync.lua `environment.guildOnly = true`, header rewritten (no whisper paths); Core/Base/Init.lua protocol 2.0; Guard.lua and Api.lua comments without whispers; tests/run.lua harness 2.0; test_load pins 2.0; test_games_sync rewritten for GUILD (WANTG and GAMES on GUILD, a lost answer asked for again on GUILD); new tests/test_no_sync_whispers.lua (source scan, options set, WHISPER rejected, 1.x refused)
- Result: R1, R2, R3 built; no whisper word left in Core/UI/Locales
- Evidence: `luajit tests/run.lua` -> "294 passed, 0 failed" (baseline 290)
- Next: T4

## 2026-12-03 17:52 | BUILD | T4 stakes at the cut (R6)
- Did: tests/test_arena.lua "a stake open across a sync cut ... is refunded once; a late accept still counts once": A's challenge, B accepts on the old version (A never sees it), A settles three times after expiry -> refunded once; later the accept arrives -> fight counts once, refund undone, the sum of both balances unchanged
- Result: no code change needed; existing rules hold
- Evidence: `luajit tests/run.lua` -> "295 passed, 0 failed"
- Next: T6 docs

## 2026-12-03 17:52 | DOC | protocol.md, README, CHANGELOG, doc.md, verify.md
- Did: docs/protocol.md 2.0 (transport GUILD only, HELLO/WANTG/GAMES on GUILD, whisper as history; header schema 3 -> 4, it was stale); README "How it syncs"; CHANGELOG Unreleased line; doc.md; verify.md. Comment audit: no new finding (the path/member findings in Init, Codec, Communication, Guard, Sync are on lines that were there before)
- Result: status verifying
- Evidence: `luajit ../tools/comment-audit.lua --strict Core` -> 13 findings, all on unchanged lines
- Next: release GuildGames 1.0.0 when the user asks (RELEASE_NOTES section with the stake rule, R5/R6); then T7 in game with two 1.0 members and one 0.x member

## 2026-12-03 17:56 | VERIFY | first in-game look (dev build)
- Did: user: "from what i can the guild games still behaves the same"; read the dev build's saved variables (last written 17:55, after the protocol 2.0 edit; the dev folder links the repo, Init.lua there says PROTOCOL_MAJOR = 2)
- Result: games unchanged as intended; the dev trace holds 334 entries, all on GUILD, none on WHISPER (counts only). The live addon in AddOns\GuildGames is still 0.19.0 and unchanged
- Evidence: GuildGames-Dev.lua SavedVariables: `["ch"] = "GUILD"` x334, "WHISPER" x0
- Next: `/ggd version` (protocol 2.0) and a second member for T7; then release 1.0.0 when the user asks

## 2026-12-03 18:01 | NOTE | correction: the trace is not proof yet
- Did: the trace row in verify.md stays open: with no other member online the old build sent no whispers either, so an all-GUILD trace cannot tell the two apart
- Result: checklist row unticked, evidence kept as a note
- Evidence: features/066-guild-only-sync/verify.md
- Next: the same check with a second member online
