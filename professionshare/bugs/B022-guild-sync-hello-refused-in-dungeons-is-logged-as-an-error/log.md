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

## 2026-12-19 23:50 | NOTE | fix chosen: a wait queue instead of A or B
- Did: the user proposed a queue filled in dungeons and sent afterwards; checked GuildGames `Api.InDungeon` (IsInInstance "party"/"raid", secret-safe); agreed: release on combat end, in memory only, per-type age limits
- Result: design settled (bug.md Fix, Decision)
- Evidence: conversation; B022 evidence shows a sync start inside the instance before the first refusal (lockdown = combat)
- Next: failing library tests, then the wait queue in LibGuildSync MINOR 12

## 2026-12-20 00:12 | FIX | LibGuildSync MINOR 12 lockdown wait queue
- Did: `libguildsync/LibGuildSync/Channel.lua` (Waiting, InInstanceCombat, DropStale, HELLO replacement, refusal kept), MINOR 12 in every module file, `tests/test_channel.lua`, `tests/test_addon.lua` pin; ProfessionShare and GuildGames `Core/Net/Communication.lua` maximumWaitSeconds; CHANGELOGs
- Result: 4 new tests FAIL before, all green after; status verifying
- Evidence: `51 passed, 4 failed` before -> libguildsync `55 passed, 0 failed`, professionshare `748 passed, 0 failed`, guildgames `794 passed, 0 failed`
- Next: deploy both addons, the user fights in a dungeon and /reloads: no lockdown ERROR, DEBUG wait lines; ship in the next ProfessionShare and GuildGames releases
