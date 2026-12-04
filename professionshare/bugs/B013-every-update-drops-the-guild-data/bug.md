# B013 Every update drops the guild data

- Status: verifying
- Severity: S2
- Reported: 2026-12-04
- Found in: 2.5.0 (behaviour since 0.4.2, visible since 2.0.0)
- Fixed in: 2.5.1
- Links: [log](log.md)

## Report
- Who saw it: the user
- Build / version: live 2.4.0 -> 2.5.0
- Where: Recipes table after logging in with a new version
- What happened (their words): "it looks like migrating now to the next version since 2.0 always wipes the cached values"
- Expected: cached guild data (other members' recipes, offers, keys, reputation, cooldowns) survives an addon update
- How often: always, on the first login after every version change

## Reproduction
- Steps: live saved data before/after the 2.4.0 -> 2.5.0 update (`ProfessionShare.lua.bak` vs `ProfessionShare.lua`):
  characters 7 -> 3, their recipes 808 -> 304, catalog 520 -> 178, offers/keys/reputation 7 -> 3. The addon log has
  `[events.versionReset] ... fromVersion=2.1.0 toVersion=2.4.0 :: chars=8 catalog=313` and
  `... fromVersion=2.4.0 toVersion=2.5.0 :: chars=6 catalog=464` on the same day. The current character's own data,
  orders and settings were unchanged.
- Offline repro: `tests/test_peer_data_epoch.lua` "an update with existing data from an older build keeps the guild data"

## Root cause
`Core/Game/Events.lua:219` (PLAYER_LOGIN): when the saved `db.version` differs from the addon version,
`Store.ResetPeerData` drops everything other members sent. Added in 0.4.2 (feature 008) as a safety net for mixed name
keys after an update; the breakage it targeted was never reproduced, and name re-keying and validation now run on every
load. A record only comes back from its owner (WANT honours only the sender's own name), so members offline, on 1.x
(hard cut in 2.0) or not opted in to sharing (2.4.0) stay missing; the many 2.x releases made it fire on most logins.

## Fix
- Change: `Core/Data/Store.lua` `Store.PEER_DATA_EPOCH = 1` and `Store.ApplyPeerDataEpoch(myName)`: reset only when
  the stored `peerEpoch` differs (nil = current, so the update to the fix keeps the data). `Core/Game/Events.lua` calls
  it instead of comparing versions; `db.version` and the name-cache invalidation still follow the version.
  `docs/protocol.md` section 5 documents the rule.
- Regression test: `tests/test_peer_data_epoch.lua` (4 tests). Before the fix: `544 passed, 3 failed`; after: `547 passed, 0 failed`.
- Protocol / schema: unchanged (new top-level scalar `peerEpoch`, not part of a record; no migration needed).
- CHANGELOG: "Fixed (B013): an update no longer drops the guild data other members sent ..." under Unreleased.

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | `547 passed, 0 failed` | pass | 2026-12-04 |
| addon loads | `tools/wow-sim.ps1 -Addon professionshare` | SIM | `0 Lua error(s) in ProfessionShare` | pass | 2026-12-04 |
| guild data kept over an update | install the next release, log in, compare character count in the Recipes table / save file before and after | NOT-VERIFIED | needs the user | | |

## Open questions
- A character "Makuma Angler" the user expected is in no save file on this PC (live, dev, TalentShare, before or
  after the update) and no log line: it never reached this client, so it is not part of this bug (needs: user, `/ps comm`
  while that character is online).

## Accepted gaps
- none yet
