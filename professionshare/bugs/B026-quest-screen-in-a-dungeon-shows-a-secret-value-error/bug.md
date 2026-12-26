# B026 Quest screen in a dungeon shows a secret value error

- Status: verifying
- Severity: S2
- Reported: 2026-12-25
- Found in: live 2.16.4 (feature 176); dev copy since 2026-12-22
- Fixed in: -
- Links: [log](log.md), related [B023](../INDEX.md)

## Report
- Who saw it: the user
- Build / version: live 2.16.4
- Where: quest windows; the loot lines around the errors are from instance 229
- What happened (their words): "again a bug appeared in the prod logs"
- Expected: the quest screen is recorded without an error
- How often: 4 times on 2026-12-25 (07:58:08 twice, 08:08:11, 08:10:12); 3 times on the dev copy on 2026-12-22

## Reproduction
- Steps: open a quest window in a dungeon while the client hides the quest giver's GUID
- Offline repro: `quest secrets: a hidden quest giver is left out, the rest of the screen is read`

## Root cause
`Core/Game/Api.lua:1827` (`questGiverUnit`): `guid:match` on the quest unit's GUID, which is a secret string; indexing it
raises "attempt to index local 'guid' (a secret string value ...)". The whole screen is lost.

## Fix
- Change: `questGiverUnit` uses the existing `readable()` check; a hidden giver gives nil, which the comparison
  (`Core/Data/QuestCheck.lua`, `comparePlace`) already treats as unknown, not as a difference
- Regression test: `tests/test_quest_secrets.lua`; FAIL before, pass after
- Protocol / schema: unchanged

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | see log | pass | 2026-12-25 |
| reported symptom gone | dev copy, tracking on: open a quest window in a dungeon | NOT-VERIFIED | needs the user | open | |

## Open questions
- none

## Accepted gaps
- none yet
