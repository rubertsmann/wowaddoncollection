# 067 Whisper cleanup run: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-01 12:26 | PLAN | Feature created
- Did: scaffolded `features/067-whisper-cleanup-run/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-01 12:26 | PLAN | spec written
- Did: spec.md: full cleanup of addon-side whisper sync in ProfessionShare and GuildGames after both cuts; library keeps its whisper logic; inventory first, then removals, source tests, docs, no behaviour change
- Result: 7 requirements, 6 tasks, 3 review focus items
- Evidence: features/067-whisper-cleanup-run/spec.md
- Next: starts after professionshare 065 and guildgames 066 ship; T1 inventory reviewed by the user

## 2026-12-03 17:54 | PLAN | T1 inventory (R1), for the user's review before anything is deleted
- Did: grep for WHISPER / whisper / WhisperTarget / RecipientOffline / RecordUnderAskedName / AskNames / peerRealm / via in Core, UI, Locales, tests of both addons (outside Libs/), after professionshare 065 (released 2.0.0) and guildgames 066 (built, unreleased)
- Result: most sync-whisper code already went with 065 and 066 (both source tests green). What is left:
  - REMOVE (sync leftovers):
    - professionshare/Core/Debug/Trace.lua:23 and guildgames/Core/Debug/Trace.lua:18: the `via=` part of the WANT/WANTG trace summary (no message carries `via` any more)
    - professionshare tests, the fake bus's WHISPER delivery branch (only the library could whisper; nothing does now): test_access:34, test_canon:39, test_craft_cooldowns:37, test_feedback:36, test_offers:35, test_reputation:34, test_soak:58, test_sync:30, test_traffic:87 (and its header line 1 "GUILD/WHISPER bus")
    - professionshare/tests/test_hardening.lua:106-114: Guard.Accept called without guildOnly (pins library behaviour the addon no longer uses; libguildsync/tests covers it): rewrite to the guild-only gate
  - RENAME (player chat / mail, R2): `Utility.WhisperTarget` at professionshare/Core/Game/MailSender.lua:406, :471 (mail recipient) and UI/Window.lua:954 (chat whisper) -> `Utility.ShortName`, the library's existing alias of the same function; library name unchanged. tests/test_whisper_target.lua, test_canon:75 and test_forever_names:44, :151 follow (file renamed to test_short_name.lua)
  - KEEP:
    - every player chat whisper: UI/Window.lua `whisper()` and its buttons, UI/OrderWindow.lua, UI/CooldownGrid.lua, Core/View/Model.lua (whisper target comments: KeyContact, order/recipe/cooldown contacts, ChatText), Core/Game/Drops.lua:51, Core/Game/Api.lua:1187, UI/Table.lua:290, the "Whisper ..." locale strings (deDE), test_craft_whisper, test_craft_cooldowns_model, test_access_model:31, test_load:145-153
    - comments saying sync is guild-only: professionshare Communication.lua:7, Sync.lua:7; guildgames Init.lua:12, Communication.lua:6, Sync.lua:6
    - tests that pin the whisper rejection: test_canon:145-149, :159-164 (via nil), test_diagnostics:127-133, test_hardening:133-155, test_whisper_target:67-75 (moves to test_short_name / test_no_sync_whispers), test_traffic:185, test_guild_only:227, both test_no_sync_whispers, guildgames test_games_sync:65
    - `Api.IsOnline` in both addons: also used by the UI (professionshare UI/Window.lua:721, guildgames UI/ArenaView.lua:575), not only by the library's offline-whisper drop
    - "via" in plain English (Store.lua:257, MailProbe.lua:559, test_mail_probe:209, Survivor.lua:23, guildgames UI/Window.lua:677): not about sync
  - Docs (T5): guildgames docs/protocol.md and README already done in 066; professionshare docs/protocol.md, docs/status.md, review/*.md still to grep
  - Stored data (R4): no whisper-only saved field found in Core/Data (no schema change)
- Evidence: grep output in this session
- Next: the user reviews this list (remove / rename / keep); then T2 (ProfessionShare) and T3 (GuildGames)
