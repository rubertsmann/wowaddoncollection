# B022 Guild sync HELLO refused in dungeons is logged as an error: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-18 18:55 | REPORT | Bug created
- Did: scaffolded `bugs/B022-guild-sync-hello-refused-in-dungeons-is-logged-as-an-error/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-18 18:55 | ROOTCAUSE | lockdown refusals are logged as ERROR, HELLO re-sent every 30 s
- Did: read the dev (18:54) and prod (18:39) journals; read LibGuildSync Channel.SendChunk / HoldsOnLockdown and the ProfessionShare channel options
- Result: all lockdown refusals in Scholomance (i289); ProfessionShare has no holdOnLockdown, so each is an ERROR and
  the HELLO is re-sent every 30 s until the lockdown ends; no popup, no data loss
- Evidence: evidence/journal.txt; Channel.lua:259 (hold check), :278 (log.Error), :282 (HELLO re-send)
- Next: the user picks fix A (holdOnLockdown HELLO), B (library: lockdown is not an error) or both
