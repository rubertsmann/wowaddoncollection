# B015 Arena dropdown shows another version for a member on the same build: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-05 00:45 | REPORT | Bug created
- Did: scaffolded `bugs/B015-arena-dropdown-shows-another-version-for-a-member-on-the-same-build/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-05 00:50 | TRIAGE | saved data: the member really ran 1.1.0
- Did: read the live SavedVariables (00:38 save) with a scratch script: HELLO trace per member, their record's arena.ver, my own load lines; read Arena.VersionOf/SameVersion, Catcher.Start (version rewrite), Channel.SendChunk / RequestHelloSoon
- Result: the only member seen announced build 1.1.0/8 at 00:37 and their record says 1.1.0; I ran 1.1.1. The dropdown was right for that session. Two real stale paths exist in code (record-only compare; a refused HELLO is never resent), written as H1/H2
- Evidence: evidence/sv-versions.md
- Next: user hovers the greyed member (theirs/mine versions) and checks the (i) builds button; if theirs = mine live but record old, fix H1 (prefer the HELLO build seen this session) and H2 (resend a refused HELLO)

## 2026-12-05 00:53 | FIX | live build first for challenging; void only after an answer; refused HELLO resent
- Did: Core/Minigames/Arena.lua (LiveVersionOf, SameVersion live first, sameRecordVersion for Answer/Bet, version void only with an answer/counter), UI/ArenaView.lua (hover text), UI/Window.lua + Locales/deDE.lua (tooltip text), libguildsync/LibGuildSync/Channel.lua (refused HELLO sets helloDueAt) + MINOR 9 -> 10 in every module, docs/protocol.md, CHANGELOGs
- Result: new tests failed before (test_team_arena "the live build from HELLO ..." 306 passed 1 failed; test_channel "a HELLO the client refuses ..." expected 1030, got nil) and pass after
- Evidence: guildgames `307 passed, 0 failed`; libguildsync `51 passed, 0 failed`; professionshare `547 passed, 0 failed`
- Next: deploy the dev build; in game with a member on the same build: the member is selectable in the dropdown; release both addons (MINOR 10 ships in each)
