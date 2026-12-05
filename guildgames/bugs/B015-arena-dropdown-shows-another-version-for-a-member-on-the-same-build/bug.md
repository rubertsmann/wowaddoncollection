# B015 Arena dropdown shows another version for a member on the same build

- Status: verifying
- Severity: S2
- Reported: 2026-12-05
- Found in: live 1.1.1 (feature 041 dropdown, 052 version rewrite)
- Fixed in: 1.2.1
- Links: [log](log.md)

## Report
- Who saw it: the user
- Build / version: live 1.1.1 at the last saved session (1.2.0 installed in AddOns at 00:33, game still running)
- Where: AZEcaught > Fights, "Gildenmitglied wählen" dropdown
- What happened (their words): "arena fight discovery seems to be broken - even though we are on the smae version - the
  dropdown in gildenmitglied wählen shows andere version. maybe it still uses the old backup logic"; follow-up: "check
  why that value even could have gotten stale"
- Expected: a member on exactly my build can be challenged (feature 038/041: same version required)
- How often: unknown

## Reproduction
- Steps: not reproduced yet
- Offline repro: none yet
- Saved data (live SavedVariables, written 2026-12-05 00:38, names left out, see evidence/sv-versions.md): the only
  member whose HELLO was seen announced build `1.1.0/8` (last at 00:37 local); their stored record carries
  `arena.ver = 1.1.0`. My own record carries 1.1.1. So at that time the record was NOT stale: the member really ran 1.1.0.

## Hypotheses (not shown yet)
- H0: no bug: the member still runs 1.1.0 (1.1.1 and 1.2.0 were released 2026-12-04/05; 1.2.0 is still in CurseForge
  review). Supported by the saved data above.
- H1: the comparison only reads the synced record (`Core/Minigames/Arena.lua:319` VersionOf, `:340` SameVersion); the
  build a member announces live in HELLO (`Channel.PeerVersions`) is ignored, so any delay in the record lags behind.
- H2: after an update the record is rewritten 5 s after login (`Core/Game/Catcher.lua:1094`) and announced by ONE
  coalesced HELLO about 30 s later; a HELLO the client refuses (AddOnMessageLockdown, seen in the trace 2026-12-04
  23:02 and 23:24) is logged and dropped, never resent (`libguildsync/LibGuildSync/Channel.lua:252`). Peers then keep
  the old version until that member's next play or window open.
- H3: a member who updated but has not logged in since keeps the old version for everybody (by design: unknown build).

## Root cause
The saved session is explained by H0 (the member ran 1.1.0). The stale paths are real and fixed on the user's request
("go ahead optimize that implementation to use the modern way"):
- `Core/Minigames/Arena.lua` SameVersion: compared only the synced record's `arena.ver`, which lags behind an update
  until the member's new revision arrives (H1).
- `libguildsync/LibGuildSync/Channel.lua` SendChunk: a refused HELLO was logged and dropped, so the new revision could
  stay unannounced until the member's next change (H2).

## Fix
- Change:
  - `Arena.LiveVersionOf(name)` (the HELLO build this session, `Communication.peerVersions`, without "/MINOR");
    `Arena.SameVersion` (dropdown, Challenge, hover text) uses it first, then the record.
  - Accept and Bet keep the record-only check (`sameRecordVersion`): the void rule runs on records on every client,
    and only the challenger's refund can be undone later, so a live-only accept could duplicate a stake.
  - `Arena.Fights`: the `version` void applies only once an answer or counter is visible (it comes with the
    defender's current `ver`), so a stale copy of the defender's record no longer voids and refunds a waiting challenge.
  - LibGuildSync MINOR 10: a refused HELLO sets `helloDueAt` (resent after HELLO_INTERVAL_SECONDS).
  - Member builds tooltip text: "the fight dropdown uses live first" (enUS key + deDE).
- Regression test: guildgames `tests/test_team_arena.lua` "team arena: the live build from HELLO decides over a stale
  record; ..." (FAIL before, pass after); libguildsync `tests/test_channel.lua` "channel: a HELLO the client refuses
  (lockdown) is sent again ..." (FAIL before, pass after).
- Protocol / schema: unchanged (protocol 2.1, schema 4; no message or stored shape change). docs/protocol.md notes the
  version rules.
- CHANGELOG: guildgames and professionshare Unreleased, libguildsync MINOR 10.

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test (GuildGames) | `luajit tests/run.lua` | OFFLINE | `307 passed, 0 failed` | pass | 2026-12-05 |
| regression test (LibGuildSync) | `luajit tests/run.lua` | OFFLINE | `51 passed, 0 failed` | pass | 2026-12-05 |
| ProfessionShare with MINOR 10 | `luajit tests/run.lua` | OFFLINE | `547 passed, 0 failed` | pass | 2026-12-05 |
| reported symptom gone | both on the same build: the member is selectable in the dropdown right after login | NOT-VERIFIED | needs the user and a guild member on the new build | | |

## Open questions
- Hover the greyed member in the dropdown: which two versions does it name (theirs / mine)? (needs: user)
- The (i) member builds button: live build vs record for that member? (needs: user)
- Which version does the member see in their own `/gg` login line? (needs: the member)

## Accepted gaps
- none yet
