# 162 Dance with 10 NPCs: spec

- Status: verifying
- Created: 2026-12-16
- Target version: not scheduled; ships with the other challenge features on a Monday (umbrella [149](../149-ten-more-weekly-challenges/spec.md))
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A weekly goal task that pays when the player has danced (`/dance`) with 10 different NPCs this week.

## The entry (C1 in 149)
```lua
{ id = "dance10", metric = "dance", kind = "goal", target = 10, maximum = TALK_MAXIMUM, reward = 30 * COIN, book = "common", rewards = BEST_REWARDS, from = Challenges.UNSCHEDULED, name = Text["Dance with 10 NPCs"], description = Text["Target a different NPC and type /dance."] }
```
deDE: "Tanze mit 10 NPCs" / "Nimm einen anderen NPC ins Ziel und tippe /dance." (the wording of the kiss task)

## Requirements
- R1: `/dance` (token DANCE) with no name after it while an NPC is targeted counts +1; each NPC id once a week.
- R2: A player, a pet, no target, `/dance Name` or another emote counts nothing; grouped counts nothing.
- R3: The danced set is per week, saved and sanitized like `kissed` (at most `MAXIMUM_TALKED`), kept over a /reload.
- R4: Reaching 10 pays 30 AzeCoin and a common spellbook once (paid mark); counting goes on for the podium.
- R5: The entry `dance10` is appended at the end of its pool with a start week (149 T1), passes "pools are valid", and its EN/DE text fits the task row.

## Non-goals
- Changing any existing challenge, the podium amounts or the rotation rule.

## Depends on
- none
- 149 T1 (start week on pool entries), so the entry can be merged before its release Monday.

## Design
- `Core/Data/Challenges.lua`: `METRICS.dance`; week fields `danced`/`dancedCount` (`cleanWeek`, `Week` repair, `ResetWeek`, all over `Challenges.NPC_SETS = { kiss = "kissed", dance = "danced" }`); `scopeStep` sets `step.newInSet = metric` for a new NPC in that set; `nextValue` +1 when the entry's metric matches.
- `Core/Game/ChallengeTracker.lua`: `Tracker.OnEmote` maps the token (KISS -> kiss, DANCE -> dance) instead of returning on anything but KISS.
- `Core/Game/Api.lua`: nothing new (`Api.HookEmote`, `Api.NpcID("target")`).
- Data shape change: additive `danced`/`dancedCount` per week, sanitized like `kissed`; no `Store.SCHEMA` bump.
- Message shape change: none.
- Pure logic lives in `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): `dance` metric and the shared emote-set rule, `danced` in the week. Verify: test_challenges "dance counts each NPC once", kiss tests still green
- [x] T2 (S): `OnEmote` handles DANCE. Verify: test_challenge_tracker "a plain /dance on an NPC counts"; "/dance Name" and a player target do not
- [x] T3 (S): entry `dance10` (with start week, see 149) + deDE + rotation lists + CHANGELOG. Verify: "pools are valid", test_store_and_locale
- [ ] T4 (S): in-game: /dance at 2 NPCs and one twice. Verify: task shows 2/10

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the same NPC twice, with a /reload in between -> still 1. Pinned by: T1
2. RF2: the emote menu sends DANCE through `C_ChatInfo.PerformEmote` while `DoEmote` is an alias -> both hooks fire, still one count (the NPC set dedups). Pinned by: T2
3. RF3: an old save without `danced` -> repaired to an empty set, kiss data untouched. Pinned by: T1

## Cross-cutting checklist
- [x] Protocol: unchanged; a record carries a value per task id, older peers skip the unknown id (`SanitizeSection`).
- [x] Stored data: additive `danced`/`dancedCount` per week, sanitized like `kissed`; no `Store.SCHEMA` bump.
- [x] Trust model: a peer value above the entry's `maximum` is dropped; no peer strings are shown.
- [x] Localization: only the id is stored/sent; name and description through `Text[...]`, deDE in `Locales/deDE.lua`.
- [x] Load order: no new file.
- [x] Packaging: n/a, no new file.
- [ ] UI layout: the task row keeps its 290 px (name 190, reward 90); simulator shot of the name and progress text.
- [x] 3D models: n/a.
- [x] Tests: test_challenges (dance set, cap, sanitize), test_challenge_tracker (DANCE on an NPC, twice, player, named, grouped).
- [ ] Docs: CHANGELOG line (with the weeks whose set moved), README challenge list, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: target, reward and book as in the entry above (149 table approved).
- 2026-12-16: user: one plan per challenge; plan only, no code until asked.

- 2026-12-16: claude: German text keeps the kiss task's words (NPC, "tippe /dance") instead of NSC and /tanzen, so the task list reads alike.

## Open questions
- none
