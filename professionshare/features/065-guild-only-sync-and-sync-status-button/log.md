# 065 Guild-only sync and sync status button: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-01 11:44 | PLAN | Feature created
- Did: scaffolded `features/065-guild-only-sync-and-sync-status-button/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-01 11:44 | PLAN | spec written (two stages + status button)
- Did: spec.md filled from the whisper inventory (A, D, H, O, W), the GUILD-vs-channel discussion and the B010 fix; status button requirements R12-R17
- Result: 17 requirements, 12 tasks, 5 review focus items, 4 open questions for the user
- Evidence: features/065-guild-only-sync-and-sync-status-button/spec.md
- Next: user answers the open questions (button default, traffic limit, stage 2 trigger, GuildGames); then T1 traffic baseline

## 2026-12-01 11:49 | DECISION | hard cut, no grace period
- Did: user: "this will be a hardcut with an announcement beforehand no grace period"; spec.md rewritten: one stage, protocol major 3, whisper code removed in the same release, announcement release first (R11, T2), 2.0.0 notes (R12)
- Result: mixed-version requirements dropped; stage 2 and its trigger removed; target version 2.0.0
- Evidence: features/065-guild-only-sync-and-sync-status-button/spec.md
- Next: user sets the cut date and whether the announcement ships now; then T1 traffic baseline

## 2026-12-01 12:26 | DECISION | catalog on request, digest range, honest status, whisper boundary
- Did: added the live-data measurement and the whisper-exemption correction to spec.md; R19-R25 (catalog on request, order digest range, honest status, stale-report test); R8 rewritten: whisper logic stays in LibGuildSync, ProfessionShare's own code drops it completely (source test); T14-T17, RF6-RF7; GuildGames split out to guildgames 066, leftovers to professionshare 067
- Result: plan covers transport, catalog and digest; explainer page with calculator: https://claude.ai/artifact/9jkVwMvR65ktUm3pkvzCir
- Evidence: measurement scripts on the live save file (counts only): SNAP median 14 / max 29 messages, without catalog 3 / 4
- Next: user answers the open questions (cut date, button default, traffic limit, catalog gaps); then T1 traffic baseline

## 2026-12-01 12:53 | PLAN | sends and reads, costs and risks, feedback
- Did: spec.md: new sections "Sends and reads" (table + recipe drop example), "Costs and risks" (9 losses, scaling note for 100+ online, the catalog-first alternative), "Feedback and status reports" (how the reader is decided, versions stay public, options A-D); two decisions (scaling note correction, no player-to-player view besides feedback); two open questions (feedback route, catalog first or full cut)
- Result: the plan lists its losses next to its wins; the dev-build feedback reader is recorded as a finding
- Evidence: explainer page sections "Before and after" and "Fewer sends, more reads": https://claude.ai/artifact/9jkVwMvR65ktUm3pkvzCir; Core/Data/Feedback.lua:52, Core/View/Model.lua:1766
- Next: open the dev-build feedback reader as a bug; user answers the open questions; then T1 traffic baseline

## 2026-12-03 07:39 | DECISION | open questions answered, implementation starts
- Did: user: "read 065 ... and implement it"; asked once: feedback route -> "its not really that confidential and not used often can go through the guild channel, doesnt need a text mentioning about visiblity as no one looks into the logs"; announcement release (T2) -> skipped for now, build 2.0 only (unreleased, the user decides on announcement and date later); scope -> full cut at once
- Result: feedback travels on GUILD like every record (no note in the dialog); T2 deferred; button on for everyone (plan default); R7 limit "not worse than today" (plan default); recipe ids shown until an entry arrives (plan default)
- Evidence: this conversation
- Next: T1 traffic baseline on today's code

## 2026-12-03 07:45 | TEST | T1 traffic baseline on the whisper protocol (2.11)
- Did: tests/test_traffic.lua: 20 members online and in sync (60 of 300 recipes each, with catalog entries; 15 shared orders), one member logs in with nothing stored; every message encoded with the real codec and counted in 225-byte chunks; 600 simulated seconds
- Result: baseline sent 601 chunks, read 620 (GUILD=1 WHISPER=600; HELLO=41 OPUSH=80 SNAP=440 WANT=40); everyone in sync; numbers pinned as BASELINE_SENT/BASELINE_READ
- Evidence: `luajit tests/run.lua` -> "traffic, login among 20: sent 601 chunks, read 620 ..." and "457 passed, 0 failed"
- Next: T3 library guildOnly (requests and answers on GUILD, gate rejects WHISPER)

## 2026-12-03 07:56 | BUILD | T3 T4 library guild-only mode (LibGuildSync MINOR 8)
- Did: libguildsync/LibGuildSync/Sync.lua: environment.guildOnly: requests carry only the canonical name on GUILD (first try and retries, timing 45/90/180 s unchanged), answers always on GUILD with the 60 s dedup, no realm learning or asked-name copies; login replies are pending entries (`helloReplyTo`) handled by `_replyToLogin`; `cancelled` pending sends are dropped; `Sync:Status(now)`; peer HELLOs kept (bounded 200, 15 min) with a `differs` hook. Guard.lua: `Accept(..., guildOnly)` rejects WHISPER ("whisper"). Channel.lua: option `guildOnly` (Send drops non-GUILD, gate passes it, trace "whisper: not used in guild-only sync"), chunk `queuedAt`, `lastSendFailureAt`, `Channel.Status(channel, now)`, RequestHello also respects the engine's lastHelloAt. MINOR 7 -> 8 in every file.
- Result: whisper paths untouched when the option is off (GuildGames suite green)
- Evidence: libguildsync `luajit tests/run.lua` -> "51 passed, 0 failed" (new: guild-only requests/answers, retry timing, three logins in 10 s, reply skipped after my HELLO, cancelled send, status, gate, channel status); guildgames -> "290 passed, 0 failed"
- Next: ProfessionShare side

## 2026-12-03 07:56 | DECISION | login reply rule and "differs" (claude)
- Did: R6 "skipped when my HELLO went out in the last 30 s" would leave a newcomer who logged in right after my HELLO without one. Built: skipped when a HELLO of mine went out AFTER the login was heard; when my last HELLO is under 30 s old the reply is deferred to the end of the interval (one HELLO then serves every login in between). R24 "differs": a member differs when its last HELLO announces a record revision I lack or an order (odig) I lack or hold older, evaluated live; what the member lacks from me is covered by the scheduled pushes (shown as "Orders: N pushes scheduled"), so each client reports what it is behind on.
- Result: spec R6/R24 text updated
- Evidence: libguildsync tests "guild-only: three logins ...", professionshare test_guild_only "status: ..."
- Next: n/a

## 2026-12-03 07:56 | BUILD | T5 T6 T7 T14 T15 T17 ProfessionShare protocol 3.0
- Did: Core/Base/Init.lua protocol 3.0; Core/Net/Sync.lua: environment.guildOnly; SNAP without catalog; WANTCAT/CATALOG (Sync.RequestMissingCatalog, suppression of asked ids and sent entries, per-entry trust, 100 ids / 40 entries per message, 10 min per id); OPUSH on GUILD, `Sync.SuppressPushed` from ORDER and OPUSH, no duplicate of my own scheduled push; DROPA on GUILD with required `to`; HELLO odigFrom; orders `differs` hook. Core/Data/Orders.lua: Digest returns the covered-from time when cut, Missing honours it. Core/Net/Communication.lua: guildOnly, REP/CDS replaceable, WANTR/WANTC/WANTCAT priority. Diagnostics whisper rows, the trace legend, DevProbe fake WHISPER trace and whisper comments removed (deDE strings with them). Old tests that pinned whisper behaviour rewritten for protocol 3.
- Result: R1-R6, R8, R9, R19-R23 built
- Evidence: `luajit tests/run.lua` -> "467 passed, 0 failed"; new tests/test_guild_only.lua (one OPUSH from three holders, newer state still pushed, one WANTCAT + one CATALOG, re-ask after 10 min, 150 shared orders -> no OPUSH, stale reports converge under 601 chunks), tests/test_no_sync_whispers.lua (source scan + guildOnly set)
- Next: T8 numbers, then T9 SyncStatus.Build

## 2026-12-03 07:56 | DEVIATION | catalog entries wait for the sender's record; trace wording
- Did: T1 traffic run showed a newcomer rejecting CATALOG entries from members whose SNAP had not arrived yet, while the other knowers had already dropped those ids. Such valid entries now wait (bounded: 40 senders x 200 entries) and are stored when the sender's record arrives and knows the recipe; otherwise forgotten. The gate's trace text is "whisper: not used in guild-only sync" (the library is shared; spec said "since protocol 3").
- Result: spec R21 and R1 updated
- Evidence: test_guild_only "catalog: an entry that arrives before the sender's record ..."
- Next: n/a

## 2026-12-03 07:56 | TEST | T8 traffic against the baseline (R7)
- Did: tests/test_traffic.lua on protocol 3.0, same scenario as T1
- Result: sent 216 chunks (baseline 601, -64 %), read 4320 (baseline 620: every GUILD message is read by 20 members); everyone in sync incl. catalog
- Evidence: "traffic, login among 20: sent 216 chunks, read 4320 (GUILD=216; CATALOG=69 HELLO=41 OPUSH=18 SNAP=42 WANT=40 WANTCAT=6) | baseline sent 601, read 620"
- Next: T9 SyncStatus.Build

## 2026-12-03 15:07 | BUILD | T9 T10 T11 status view, button, dev triggers
- Did: Core/View/SyncStatus.lua (pure: Build(channelStatus, syncStatus, now) -> state, title, summary, lines; Current() reads Communication; devOverride hook), UI/SyncStatusButton.lua (16 px light right of the title, tooltip refreshed every 1 s while hovered, colour every 2 s while shown, click = Debug tab, shift-click = /ps comm, ui.hideSyncButton), UI/Window.lua (attach, minimap summary line), UI/Alerts.lua (Sync section setting), UI/DevProbe.lua (Triggers "stuck" and "backlog" toggles, nothing sent), both TOCs, deDE strings
- Result: R13-R18 built; R14, R15, RF5 offline
- Evidence: tests/test_sync_status.lua; `luajit tests/run.lua` -> "473 passed, 0 failed"
- Next: docs

## 2026-12-03 15:07 | DOC | T12 docs
- Did: docs/protocol.md section 21 (+ transport line), README (trust model, compatibility, status light), CHANGELOG 2.0.0 (unreleased), RELEASE_NOTES 2.0.0 (R12), docs/status.md, libguildsync/CHANGELOG.md MINOR 8 (MINOR 7 dated as released with 1.10.1), doc.md, verify.md, spec.md (status verifying, tasks ticked, R6/R21/R24 wording, decisions, open questions), INDEX.md
- Result: feature is verifying; nothing committed, nothing released, TOC version unchanged (1.10.1)
- Evidence: professionshare 473, libguildsync 51, guildgames 290 passed; comment-audit libguildsync 0 findings
- Next: user: in-game checklist in verify.md (button states, click, setting, minimap line) and T13 with a second member; decide the announcement release (T2, R11) and its date; run review-professionshare on the change before done; open the dev-build feedback reader finding as a bug
