# B022 Guild sync HELLO refused in dungeons is logged as an error

- Status: verifying
- Severity: S3
- Reported: 2026-12-18
- Found in: 2.16.0 / 2.16.0-dev (seen since 1.4.1, 2026-11-24, as WANT)
- Fixed in: 2.16.3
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
- Decision (the user, 2026-12-19): neither A nor B alone; a wait queue: messages wait while in combat in a dungeon or
  raid and go out after it ("an extra queue which gets filled when we are in the dungeon ... once we leave send these
  messages"); released on combat end (the lockdown is combat, not the whole instance), in memory only (agreed: "makes
  sense"), per-type age limits.
- Change: `libguildsync/LibGuildSync/Channel.lua` (MINOR 12, every module file bumped): `Channel.InInstanceCombat`,
  `Channel.Waiting` (shared wait: predicted lockdown, or a refusal less than LOCKDOWN_RETRY_SECONDS 15 ago; DEBUG at
  start and end), `SendQueued` sends nothing while waiting, `SendChunk` keeps a lockdown-refused chunk (no ERROR, no
  failure, no extra HELLO), `Channel.DropStale` + option `maximumWaitSeconds` (default MAXIMUM_WAIT_SECONDS 1800), a
  newer HELLO replaces a waiting one and keeps `login`, `Status().waiting`. `holdOnLockdown` / `HoldsOnLockdown` /
  `LOCKDOWN_HOLD_SECONDS` removed. ProfessionShare `Core/Net/Communication.lua`: `maximumWaitSeconds = { DROP = 900,
  DROPA = 900 }`; GuildGames `Core/Net/Communication.lua`: `{ DUEL = 300 }` instead of `holdOnLockdown`.
- Regression test: `libguildsync/tests/test_channel.lua` 5 tests (lockdown wait, outside/secret unchanged, refusal
  retry without ERROR, HELLO replacement, stale drop). FAIL before: 4 of them (`nothing handed to the client in a
  lockdown: expected 0, got 2`, `one try: expected 1, got 2`, `one HELLO waits: expected 1, got 3`, `only the message
  without a short limit goes out: expected 1, got 2`); after: `55 passed, 0 failed`. ProfessionShare
  `tests/test_send_backlog.lua` pins the limits (`748 passed, 0 failed`); GuildGames `794 passed, 0 failed`.
- Protocol / schema: unchanged (nothing on the wire changes; the login flag of a replaced HELLO is carried over)
- CHANGELOG: ProfessionShare and GuildGames "Unreleased" lines; libguildsync MINOR 12

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` (libguildsync, professionshare, guildgames) | OFFLINE | `55 passed, 0 failed` / `748 passed, 0 failed` / `794 passed, 0 failed` | pass | 2026-12-20 |
| reported symptom gone | fight in a dungeon with the new build, /reload after it: no `refused an addon message` ERROR, DEBUG "addon messages wait" / "go out again" lines | NOT-VERIFIED | needs the user | | |

## Open questions
- Fix choice (needs: user): A) ProfessionShare `holdOnLockdown = { HELLO = true }` (HELLO waits in the queue, one DEBUG
  line, goes out after the lockdown; other types still ERROR), or B) LibGuildSync logs every AddOnMessageLockdown refusal
  at WARNING/DEBUG and does not count it in sendFailures (all addons, LibGuildSync MINOR bump), or both.

## Accepted gaps
- none yet
