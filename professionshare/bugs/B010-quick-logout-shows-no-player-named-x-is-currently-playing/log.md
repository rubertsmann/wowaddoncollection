# B010 Quick logout shows no player named X is currently playing: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-01 11:22 | REPORT | Bug created
- Did: scaffolded `bugs/B010-quick-logout-shows-no-player-named-x-is-currently-playing/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-01 11:22 | ROOTCAUSE | heard-recently rule keeps a just-logged-out character "online"
- Did: read `libguildsync/LibGuildSync/Channel.lua` RecipientOffline/SendQueued and `Sync.lua` login reply, OPUSH, pulls; `git diff professionshare/v1.4.2 HEAD -- libguildsync/LibGuildSync` is empty
- Result: whispers queued after a login HELLO go out after a quick logout; no send result or event reports it, only the chat line
- Evidence: Channel.lua RecipientOffline (roster offline AND not heard for 120 s)
- Next: user decision on the fix

## 2026-12-01 11:40 | FIX | hide the notice, log it silently
- Did: user chose "just hide the message and put it into the internal logs"; Channel.lua chat filter + CHAT_MSG_SYSTEM handler + whisperedAt, rate-limited Debug line; MINOR 7; tests in test_channel.lua, test_addon.lua MINOR pin
- Result: both new tests FAIL before (`expected true, got false`), lib suite `43 passed, 0 failed`, ProfessionShare `456 passed, 0 failed`
- Evidence: luajit tests/run.lua output
- Next: in-game check with a second character logging in and out quickly; then release (ProfessionShare and GuildGames both embed the lib)
