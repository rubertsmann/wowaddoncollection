# Challenge duel champion

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A weekly goal task, **Beat 10 NPCs in duels**: win a companion duel against 10 different NPCs this week (each NPC
once; a dungeon boss counts like any NPC). At 10 it pays 40 AzeCoin and the week's common spellbook once, then keeps
counting for the top 3. Losses, draws, duels ended by combat and duels against players count nothing. Only while you
are not in a group.

## How to use
- UI: the task row on the Challenges panel in the week it is in the rotation; duels start from the duel icon at a
  targeted NPC or a dungeon boss's dialogue.
- Dev: `/ggd ch add duels10` puts it into this week (dev database).

## How it works
- `Core/Game/ChallengeTracker.lua`: `Tracker.OnDuelChanged` on `DUEL_CHANGED`: the first time a session is `ended`
  (marked `session.challengeNoted`), a winner `a`/`b` that `Duels.mySides` plays and a `session.npc` note `duelWins`
  with `{ npc = session.npc.npc }`.
- `Core/Data/Challenges.lua`: metric `duelWins` in `Challenges.NPC_SETS` (shared with kiss and dance): week fields
  `duelled`/`duelledCount`, each NPC once, at most `MAXIMUM_TALKED` (500). Entry `duels10` at the end of WEEKLY,
  `from = Challenges.UNSCHEDULED` until 149 T12.
- Data (SavedVariables): additive `duelled`/`duelledCount` per week, sanitized and repaired when missing; no
  `Store.SCHEMA` bump. Not sent to peers.
- Messages: no change (the record carries `duels10 = value`).

## Localization
deDE "Besiege 10 NPCs im Duell" / "Gewinne ein Begleiterduell gegen einen anderen NPC."

## Limits and known issues
- Not in any week until 149 T12 sets its release Monday.
- Dungeon boss duels inside a group count nothing (the solo rule of every task).

## Changelog line
- New: weekly task **Beat 10 NPCs in duels** (each NPC once): 40 AzeCoin and a common spellbook.
