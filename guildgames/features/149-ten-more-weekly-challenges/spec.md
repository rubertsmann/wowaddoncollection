# 149 Ten more weekly challenges: spec

(Umbrella since 2026-12-16: each challenge has its own feature 162-172. This feature keeps the shared work: start
weeks on pool entries, the in-game probe, and the final rotation/release check. The folder name stays.)

- Status: in-progress
- Created: 2026-12-16
- Target version: not scheduled (not the next feature); the pool change lands on a Monday 00:00 UTC when it ships
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Eleven new challenges (ten weekly tasks, one timed run) that ask for something other than "kill N of X", built one
feature each, merged safely before their release Monday and switched on together.

## What exists (2026-12-16)
| Pool | Entries | Metrics |
|---|---|---|
| WEEKLY (13) | bugs20, beasts50, multikill, talk15, elites10, walk2000, longwalk, kills100, undead30, humans40, rares3, walk5000, circle | kills (family/type/class filters), multikill, npcTalk, footDistance (total/stretch), circle |
| ACTIVE (4) | rush_kills, rush_talk, rush_walk, rush_multi | kills, npcTalk, footDistance, multikill |
| SPECIAL (1) | kiss15 | kiss |

## The challenges
| # | Feature | id | Kind | What counts | Target | AzeCoin | Book | Needs probe |
|---|---|---|---|---|---|---|---|---|
| C1 | [162](../162-challenge-dance-with-10-npcs/spec.md) | `dance10` | goal | /dance on a different NPC | 10 | 30 | common | - |
| C2 | [163](../163-challenge-big-game-kills/spec.md) | `biggame15` | goal | dragonkin, giant, elemental kills | 15 | 50 | - | - |
| C3 | [164](../164-challenge-giant-slayer/spec.md) | `upkill5` | goal | kills 3+ levels above me ("??" counts) | 5 | 60 | epic | - |
| C4 | [165](../165-challenge-tourist-zones/spec.md) | `zones6` | goal | zones with 100 yd on foot | 6 | 40 | rare | - |
| C5 | [166](../166-challenge-swim-500-yards/spec.md) | `swim500` | goal | yards swum | 500 | 30 | - | - |
| C6 | [167](../167-challenge-catch-20-fish/spec.md) | `fish20` | goal | fishing catches | 20 | 40 | - | P1 |
| C7 | [168](../168-challenge-close-call-kills/spec.md) | `closecall5` | goal | kills under 25% own health | 5 | 50 | rare | P2 |
| C8 | [169](../169-challenge-untouchable-kill-streak/spec.md) | `untouch` | best | longest kill streak without dying | - | podium | - | P3 |
| C9 | [170](../170-challenge-duel-champion/spec.md) | `duels10` | goal | companion duels won vs a different NPC | 10 | 40 | common | - |
| C10 | [171](../171-challenge-bunny-hop-run/spec.md) | `rush_hop` | run | jumps 3+ yd apart in 5 min | - | run podium | - | P4 |
| C11 | [172](../172-challenge-kill-20-level-1-enemies/spec.md) | `lvl1kill20` | goal | kills of level 1 enemies | 20 | 30 | - | P5 |

Books after the change: 11 of 23 weekly tasks (5 common, 4 rare, 2 epic). Weekly pool 13 -> 23 (+ kiss15 special), runs 4 -> 5.

## Requirements
- R1: A WEEKLY or ACTIVE entry may carry `from` (server time, a Monday 00:00 UTC); it is in the rotation only for
  weeks that start at or after `from`. Weeks before keep exactly today's sets (the rotation test does not move).
- R2: Until a release date is chosen, new entries carry `from = Challenges.UNSCHEDULED` (a far-future Monday), so a
  feature can be merged and released with other work without changing any week.
- R3: The probe (`/ggd chprobe`, dev-only) answers P1-P5 and its results are in `docs/api-findings.md` before any
  probe-dependent feature (167, 168, 169, 171, 172) is built; a failed read drops or adjusts that feature (DEVIATION).
- R4: At release: all built entries get the same `from` (the release Monday), the rotation test pins the new sets
  from that week, and the CHANGELOG names the first weeks with the new sets.

## Non-goals
- The challenge rules themselves (in 162-172); changing existing entries or podiums.

## Design
- `Core/Data/Challenges.lua`: `live(pool, weekStart)` skips entries with `from > weekStart`; `WeekSet` passes the
  week's start time; `Challenges.UNSCHEDULED`.
- `tests/test_challenges.lua` "pools are valid": `from` allowed on every pool (a Monday 00:00 UTC for WEEKLY/ACTIVE);
  new test "an entry with a later start leaves earlier weeks untouched".
- `UI/ChallengeDev.lua` (the existing dev-only challenge file, no TOC change): `/ggd ch probe on|off` prints P1-P5 live
  and keeps the lines in `db.challengeProbe` (dev SavedVariables, last 300).
- Data/message shape: none.

## Tasks
- [x] T1 (M): `from` on WEEKLY/ACTIVE + `UNSCHEDULED`. Verify: test_challenges "an entry with a later start leaves earlier weeks untouched", rotation test unchanged.
- [ ] T7 (S): probe `/ggd ch probe on|off` for P1-P5 (code done, in-game run open); results into `docs/api-findings.md`. Verify: user run in game, findings file.
- [x] T12 (S): prepare the start: one start for all built entries (`Challenges.SECOND_START`), rotation test on a trial Monday, simulator shots of all new rows EN/DE. Verify: test_challenges "the second set starts together on one Monday, and every entry gets its week", evidence/new-rows-*.webp.
- [ ] T13 (S): release step, needs the user's Monday and the probe results (T7): put the Monday (00:00 UTC) into `Challenges.SECOND_START`, retire entries whose probe failed, update the pinned week sets, CHANGELOG line. Verify: suite green.

## Probes (T7, before any probe-dependent feature)
| # | Question | For |
|---|---|---|
| P1 | Does `IsFishingLoot()` exist and say true on a fishing loot window, false on a corpse, also with auto-loot? | 167 |
| P2 | Is `UnitHealth("player")` / `UnitHealthMax("player")` readable in combat, or secret? | 168 |
| P3 | Does `PLAYER_DEAD` fire on death, and not on feign death? | 169 |
| P4 | Does a `hooksecurefunc("JumpOrAscendStart")` hook fire on space, also while moving and when space is held? | 171 |
| P5 | Does a level 1 critter kill and a level 1 enemy kill (by a high-level character) fire `ENEMY_KILLED`? | 172 |

## Review Focus
1. RF1: a challenge feature is released with unrelated work before its Monday -> no week changes (UNSCHEDULED). Pinned by: T1
2. RF2: members on the old and the new version in the release week see different sets from `from` on -> records keyed by id, nothing breaks (as documented in the skill). Pinned by: T13 CHANGELOG
3. RF3: a probe-dependent feature built before its probe -> forbidden by its spec "Depends on". Pinned by: T7

## Cross-cutting checklist
- [x] Protocol: unchanged.
- [x] Stored data: none here (the features add their own per-week fields).
- [x] Trust model: n/a, no peer data here.
- [x] Localization: n/a here.
- [x] Load order: a probe file only if the existing dev-only probe file does not fit; dev-only.
- [x] Packaging: the probe is dev-only (`dev.replace`), never in the release zip.
- [x] UI layout: n/a here; each feature checks its row; 147 (text fits its row) should land first.
- [x] 3D models: n/a.
- [x] Tests: test_challenges start-week test.
- [ ] Docs: docs/api-findings.md (probes), CHANGELOG at release.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user: the ten challenges, targets, rewards and books as in the table are fine.
- 2026-12-16: user: not the next feature; ships some later Monday, no date yet.
- 2026-12-16: user: the in-game probe (T7) runs first.
- 2026-12-16: user: add "kill 20 level 1" (C11, `lvl1kill20`, 30 AzeCoin, no book); a "??" level never counts.
- 2026-12-16: user: one plan per challenge (features 162-172); plan only, no code until asked.
- 2026-12-16: entries carry a start time (`from`) so features can merge before their Monday (GuildGames releases
  often; an appended entry would otherwise move every unseen week at the next unrelated release).
- 2026-12-16: user: shorter task names (163, 164, 165 deDE, 168, 169, 170, 172); C11 without a level gate; Bunny hop kept as a fun run. 147 should ship before these.

- 2026-12-16: user: build all features first, in-game validation only at the end of the whole chain (incl. the probe run).

## Open questions
- Release Monday (needs: user, when the feature is picked up)
