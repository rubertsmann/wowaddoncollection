# B022 Guild sync HELLO refused in dungeons is logged as an error

- Status: confirmed
- Severity: S3
- Reported: 2026-12-18
- Found in: 2.16.0 / 2.16.0-dev (seen since 1.4.1, 2026-11-24, as WANT)
- Fixed in: -
- Links: [log](log.md)

## Report
- Who saw it: the user, in the prod and dev journals
- Build / version: live 2.16.0 and dev 2.16.0-dev
- Where: Scholomance (instance 289), group, combat
- What happened (their words): "check the dev logs - addon message lockdown"
- Expected: a message the client refuses for a known, temporary reason (lockdown in an instance) is not an ERROR
- How often: every time in a dungeon in combat (prod x6 at 18:27, dev x2 at 18:39 and 18:54)

## Reproduction
- Steps: be in a dungeon in combat when a HELLO goes out (on login/reload, after a change of my data such as a counted loot, or the 30 s re-send)
- Offline repro: none yet (libguildsync tests stub SendAddonMessage results; a lockdown result can be forced there)
- Evidence: evidence/journal.txt

## Hypotheses (not shown yet)
- none

## Root cause
`libguildsync/LibGuildSync/Channel.lua:278` (Channel.SendChunk): a refusal with reason AddOnMessageLockdown is held only
for types in the channel's `holdOnLockdown`; ProfessionShare sets none (`professionshare/Core/Net/Communication.lua:31`,
GuildGames holds DUEL), so every refused chunk is logged `log.Error(...)`, counted in sendFailures and, for HELLO,
re-sent 30 s later (HELLO_INTERVAL_SECONDS) - refused again while the lockdown lasts. No popup (Log.Error does not call
the error handler) and no data loss (the re-sent HELLO carries every change), but the journal and the bug-report
snapshot fill with false ERROR lines and sendFailures counts them.

## Fix
- Change: <files and what changed>
- Regression test: <test name; FAIL before, pass after>
- Protocol / schema: <unchanged | decision>
- CHANGELOG: <"Fixed: ..." line under Unreleased>

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | <output line> | | |
| reported symptom gone | <in-game steps> | NOT-VERIFIED | needs the user | | |

## Open questions
- Fix choice (needs: user): A) ProfessionShare `holdOnLockdown = { HELLO = true }` (HELLO waits in the queue, one DEBUG
  line, goes out after the lockdown; other types still ERROR), or B) LibGuildSync logs every AddOnMessageLockdown refusal
  at WARNING/DEBUG and does not count it in sendFailures (all addons, LibGuildSync MINOR bump), or both.

## Accepted gaps
- none yet
