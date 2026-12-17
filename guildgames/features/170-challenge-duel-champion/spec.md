# 170 Duel champion: beat 10 NPCs: spec

- Status: verifying
- Created: 2026-12-16
- Target version: not scheduled; ships with the other challenge features on a Monday (umbrella [149](../149-ten-more-weekly-challenges/spec.md))
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A weekly goal task that pays for companion duels won against 10 different NPCs.

## The entry (C9 in 149)
```lua
{ id = "duels10", metric = "duelWins", kind = "goal", target = 10, maximum = TALK_MAXIMUM, reward = 40 * COIN, book = "common", rewards = BEST_REWARDS, from = Challenges.UNSCHEDULED, name = Text["Beat 10 NPCs in duels"], description = Text["Win a companion duel against a different NPC."] }
```
deDE: "Besiege 10 NSCs im Duell" / "Gewinne ein Begleiterduell gegen einen anderen NSC."

## Requirements
- R1: A companion duel against an NPC (`session.npc` set) that ends with my side as `session.winner` counts +1; each NPC id once a week.
- R2: A loss, a draw, an end without a winner, a duel against a player and an aborted duel (combat) count nothing.
- R3: Dungeon boss duels count like any NPC duel (each boss id once), but only solo: a duel while grouped counts nothing (the solo gate of every metric).
- R4: The duelled set is per week, saved and sanitized like `talked`.
- R5: Reaching 10 pays 40 AzeCoin and a common spellbook once.
- R6: The entry `duels10` is appended at the end of its pool with a start week (149 T1), passes "pools are valid", and its EN/DE text fits the task row.

## Non-goals
- Changing any existing challenge, the podium amounts or the rotation rule.

## Depends on
- none (shares the NPC-set rule with 162 if that is built first)
- 149 T1 (start week on pool entries), so the entry can be merged before its release Monday.

## Design
- `Core/Data/Challenges.lua`: `METRICS.duelWins`; week fields `duelled`/`duelledCount` through the shared NPC-set rule (`Challenges.NPC_SETS`, from 162).
- `Core/Game/ChallengeTracker.lua`: `addon.Events.On("DUEL_CHANGED", ...)`: on `phase == "ended"`, once per session (`session.challengeNoted`), `Duels.mySides[session.winner]` and `session.npc` -> note `duelWins` with `{ npc = session.npc.npc }`.
- Solo gate: duels already refuse during combat; grouped duels count nothing like every metric.
- Data shape change: additive `duelled`/`duelledCount` per week, sanitized; no `Store.SCHEMA` bump.
- Message shape change: none.
- Pure logic lives in `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `duelWins` metric and `duelled` set. Verify: test_challenges "a duel win counts each NPC once"
- [x] T2 (M): `DUEL_CHANGED` handler, once per session. Verify: test_challenge_tracker "a won NPC duel counts, a loss does not"
- [ ] T3 (S): entry `duels10` (with start week, see 149) + deDE + rotation lists + CHANGELOG. Verify: suite green
- [ ] T4 (S): in-game: win against an NPC, then again, then lose to another. Verify: 1/10

## Review Focus (failure modes a happy-path test would miss)
1. RF1: `DUEL_CHANGED` fires several times for one ended session -> counts once. Pinned by: T2
2. RF2: a player duel (a guildmate's alt) -> nothing. Pinned by: T2
3. RF3: the winner is a side my input does not play (spectating, a remote duel) -> nothing. Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged; a record carries a value per task id, older peers skip the unknown id (`SanitizeSection`).
- [x] Stored data: additive `duelled`/`duelledCount` per week, sanitized; no `Store.SCHEMA` bump.
- [x] Trust model: a peer value above the entry's `maximum` is dropped; no peer strings are shown.
- [x] Localization: only the id is stored/sent; name and description through `Text[...]`, deDE in `Locales/deDE.lua`.
- [x] Load order: no new file.
- [x] Packaging: n/a, no new file.
- [ ] UI layout: the task row keeps its 290 px (name 190, reward 90); simulator shot of the name and progress text.
- [x] 3D models: n/a.
- [ ] Tests: test_challenges (NPC set), test_challenge_tracker (win vs NPC, the same NPC again, loss, player duel, `DUEL_CHANGED` twice for one ended session).
- [ ] Docs: CHANGELOG line (with the weeks whose set moved), README challenge list, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: target, reward and book as in the entry above (149 table approved).
- 2026-12-16: user: one plan per challenge; plan only, no code until asked.
- 2026-12-16: user: names short enough for the 190 px name box (detail goes into the description); 147's shrink-then-"..." stays only as a safety net.

- 2026-12-16: build: the NPC-set rule of 162 is shared: `Challenges.EMOTE_SETS` is renamed `Challenges.NPC_SETS` and
  holds `duelWins = "duelled"` next to kiss and dance (`step.newEmote` -> `step.newInSet`). The tracker marks
  `session.challengeNoted` on the first `DUEL_CHANGED` with `phase == "ended"`, so later fires for the same session
  count nothing; a winner counts only when `Duels.mySides[winner]`.
- 2026-12-16: T3 split: entry, deDE and CHANGELOG now; rotation lists and the simulator shot with 149 T12.

## Open questions
- none
