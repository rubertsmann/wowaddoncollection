# B020 Left click on a player in the guild roster shows Lua errors: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 18:05 | REPORT | Bug created
- Did: scaffolded `bugs/B020-left-click-on-a-player-in-the-guild-roster-shows-lua-errors/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-11 18:05 | TRIAGE | No ProfessionShare path from a roster click to a Lua error popup; the log has not arrived
- Did: searched the developer's live and dev SavedVariables for the reporter's feedback; read every hook ProfessionShare installs (Events.lua, Drops.lua, MailCompose.lua, LibGuildSync Guild.lua/Channel.lua); listed global writes with `luajit -bl` over every .toc file
- Result: no bug-type message with a log newer than 2026-11-24 in the saved data (newest feedback without a log: 2026-12-05, "Please fix this" / "Pls respond", unknown if related). No hook into the guild roster, no global writes, game event handlers are wrapped in Log.Protected. Hypotheses H1-H3 in bug.md
- Evidence: SavedVariables feedback table (live file saved 2026-12-11 17:48); `luajit -bl` GSET count 0
- Next: ask the reporter the open questions (which tab, the error text with its file name, does it happen with only ProfessionShare on); log in on the developer's character while the reporter is online so their Feedback record syncs
