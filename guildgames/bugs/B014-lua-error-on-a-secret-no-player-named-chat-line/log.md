# B014 Lua error on a secret no-player-named chat line: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-04 23:26 | REPORT | Bug created
- Did: scaffolded `bugs/B014-lua-error-on-a-secret-no-player-named-chat-line/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-04 23:26 | ROOTCAUSE | type() lets a secret string through to text:match
- Did: read `libguildsync/LibGuildSync/Channel.lua` NotFoundName / OnSystemMessage / FilterSystemMessage against the stack
- Result: `type(text) ~= "string"` passes a secret; `text:match` indexes it -> error. Same call in the chat filter.
- Evidence: evidence/lua-error.txt; FAIL tests/test_channel.lua :: channel: a system line the client hands over as a secret is left alone (no error, not hidden) -> `51 passed, 1 failed`
- Next: fix in NotFoundName, bump MINOR

## 2026-12-04 23:28 | FIX | NotFoundName ignores secrets, LibGuildSync MINOR 9
- Did: `Channel.NotFoundName` returns nil when `issecretvalue(text)`; MINOR 8 -> 9 in Core.lua, every module file and the pinned value in tests/test_addon.lua
- Result: libguildsync `52 passed, 0 failed`, guildgames `304 passed, 0 failed`, professionshare `547 passed, 0 failed`
- Evidence: luajit tests/run.lua in all three folders
- Next: release GuildGames (and ProfessionShare, same library) when the user asks; then in-game check (no Lua error in an instance/combat)

## 2026-12-04 23:35 | FIX | notice handling removed instead of patched
- Did: user said the logic is no longer needed; both addons set `guildOnly = true` (Communication.lua, Sync.lua), so no addon whisper is sent. Removed NotFoundName, the CHAT_MSG_SYSTEM filter/frame registration, whisperedAt, offlineNotices and the constants from `libguildsync/LibGuildSync/Channel.lua`; FilterSystemMessage/OnSystemMessage kept as no-ops for hooks of older copies; two old tests replaced by one
- Result: libguildsync `50 passed, 0 failed`, guildgames `304 passed, 0 failed`, professionshare `547 passed, 0 failed`
- Evidence: luajit tests/run.lua in all three folders
- Next: release GuildGames and ProfessionShare when the user asks; then in-game check (no Lua error in an instance/combat)
