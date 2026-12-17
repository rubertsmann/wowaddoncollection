# Challenge dance with 10 NPCs

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A weekly goal task, **Dance with 10 NPCs**: target an NPC and type a plain `/dance`. Each NPC counts once a week.
At 10 it pays 30 AzeCoin and the week's common spellbook once; it keeps counting for the top 3 after the week.
It counts only while you are not in a group.

## How to use
- UI: the task row on the Challenges panel in the week it is in the rotation.
- Commands: `/dance` (also the emote menu) with an NPC targeted; `/dance Name` and a player target do not count.
  Dev: `/ggd ch add dance10` puts it into this week (dev database), `/ggd ch emote on` prints the emotes seen.

## How it works
- Pool entry `dance10` at the end of `Challenges.WEEKLY` (`Core/Data/Challenges.lua`), `from = Challenges.UNSCHEDULED`
  until the release Monday is set (149 T12), so no week moves before that.
- Metric `dance`: `Challenges.NPC_SETS` maps each emote metric to its week field (`kiss` -> `kissed`, `dance` ->
  `danced`); one rule counts a new NPC id per set (`scopeStep` -> `step.newInSet`, `nextValue`).
- Data (SavedVariables): additive `danced` (NPC id -> true, at most `MAXIMUM_TALKED`) and `dancedCount` per week,
  sanitized and repaired like `kissed`; no `Store.SCHEMA` bump. `ResetWeek` (dev) now also clears the emote sets.
- Messages: no change; the record carries `dance10 = value`, older peers drop the unknown id.
- Client: `ChallengeTracker.OnEmote` maps the token (KISS -> kiss, DANCE -> dance) from the existing `DoEmote` and
  `C_ChatInfo.PerformEmote` hooks.

## Localization
Name and description through `Text[...]`; deDE "Tanze mit 10 NPCs" / "Nimm einen anderen NPC ins Ziel und tippe
/dance." Only the id goes on the wire.

## Limits and known issues
- Not in any week until 149 T12 sets its release Monday.
- `/tanzen` on a German client sends the same DANCE token (not checked in game yet).

## Changelog line
- New: weekly task **Dance with 10 NPCs** (a plain `/dance` on a targeted NPC, each NPC once a week): 30 AzeCoin and a common spellbook.
