# Kiss challenge with medallion reward

Status: draft | Since version: unreleased | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
From 2026-12-16 00:00 UTC every week has a fifth task, **Kiss 15 NPCs**: target an NPC and type a plain `/kiss`.
Each NPC counts once a week, only solo. Reaching 15 pays 25 Heart Medallions (feature 128); past the target the top 3
of the week get the usual 90 / 60 / 40 AzeCoin.

## How to use it
Challenges panel, 5th row. Target any NPC (friendly or not), `/kiss`. `/kiss Name` and kisses without an NPC target do
not count.

## How it works
- `Challenges.SPECIAL`: weekly tasks outside the rotation; each joins the current week from its `from` time
  (`Challenges.Week(weekKey, now)`), also a week frozen before; ended weeks are not changed. Retire with
  `retired = true`.
- Metric `kiss`: `Tracker.OnEmote` from `Api.HookEmote` (hooksecurefunc on `DoEmote`): token `KISS`, empty target text,
  `Api.NpcID("target")`; `Challenges.Note(..., "kiss", 1, { npc })`; the week keeps `kissed` NPC ids.
- Reward: goal field `items = { id, count }`; `payGoal` -> `Items.Give(id, why, count)` (up to the stack); the
  completion event carries `items`; the tracker prints the chat line.
- Records: the value per task id like every task; older peers skip the unknown id.

## Limits and known issues
- Needs the release on the player's client to see the task; older clients do not count it.
- 25 medallions per week are a large reward (see spec Decisions).
- A downgrade to 1.12 resets the local progress of a week that holds `kiss15`.

## Localization
Task name and description EN/DE; the German text also names `/kiss` (open question whether German clients accept it).
