# B013 Every update drops the guild data: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-04 22:56 | REPORT | Bug created
- Did: scaffolded `bugs/B013-every-update-drops-the-guild-data/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-04 22:56 | ROOTCAUSE | version change drops peer data
- Did: read Core/Game/Events.lua PLAYER_LOGIN and Store.ResetPeerData; compared live saves before/after 2.4.0 -> 2.5.0
- Result: every version change drops other members' data (chars 7 -> 3, catalog 520 -> 178); own data intact
- Evidence: addon log lines events.versionReset 2.1.0->2.4.0 and 2.4.0->2.5.0
- Next: regression test, then fix with a peer data epoch

## 2026-12-04 23:05 | FIX | peer data epoch instead of the addon version
- Did: Store.PEER_DATA_EPOCH + Store.ApplyPeerDataEpoch (Core/Data/Store.lua), call in Core/Game/Events.lua, tests/test_peer_data_epoch.lua, docs/protocol.md, CHANGELOG
- Result: before `544 passed, 3 failed`; after `547 passed, 0 failed`; wow-sim 0 Lua errors
- Evidence: luajit tests/run.lua; tools/wow-sim.ps1 -Addon professionshare
- Next: user decides on commit/release; then in-game check that an update keeps the guild data
