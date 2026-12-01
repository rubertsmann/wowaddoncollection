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
