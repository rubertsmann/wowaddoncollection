# 149 Ten more weekly challenges: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:08 | PLAN | Feature created
- Did: scaffolded `features/149-ten-more-weekly-challenges/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:08 | PLAN | Ten challenges planned
- Did: read the pools in `Core/Data/Challenges.lua` (13 weekly, 4 runs, kiss15) and the tracker; filled spec.md with
  C1-C10 (dance10, biggame15, upkill5, zones6, swim500, fish20, closecall5, untouch, duels10, rush_hop), three batches,
  probes P1-P4
- Result: plan ready, no code changed
- Evidence: spec.md "The ten" table
- Next: user answers the open questions in spec.md (the list, release Monday, batch order), then T1

## 2026-12-16 11:20 | DECISION | Plan approved, C11 added, probe first
- Did: user approved the ten as listed; added C11 `lvl1kill20` (kill 20 level 1 enemies, 30 AzeCoin, no book) with
  probe P5 (do critters / level 1 enemies reach the "fought me" kill list); moved the probe T7 before all batches;
  target version set to "not scheduled"
- Result: spec.md and verify.md updated; plan only, no code
- Evidence: spec.md "Decisions"
- Next: when the feature is picked up: T7 (write `/ggd chprobe` for P1-P5, hand the user the in-game steps)

## 2026-12-16 11:55 | DECISION | Split into 162-172, umbrella role, plan review
- Did: one feature per challenge (162-172, ids 150-161 were taken by other addons); 149 keeps T1 (start time `from`
  on pool entries, `UNSCHEDULED`), T7 (probe P1-P5) and T12 (release step); reviewed all twelve plans against the code
- Result: fixed in the plans: 165 zone key (PlayerPosition's map is the continent id; use Api.PlayerMapID), 164 level
  side table, 169 streak inside the kill step, 170 dungeon duels solo only, 149 book count 11 of 23. Open for the
  user: names too long for the 190 px row, C11 alt farming, Bunny hop wins by holding keys
- Evidence: spec.md of 149 and 162-172; Core/Game/Api.lua:293 PlayerMapID, :659 PlayerPosition
- Next: user answers the three open review points; then 149 T1 and T7 when the work is picked up

## 2026-12-16 12:10 | DECISION | Review answers
- Did: names shortened in 163/164/165/168/169/170/172; C11 and Bunny hop kept as planned
- Result: spec.md updated; still plan only
- Evidence: user answer to the plan review (2026-12-16)
- Next: unchanged (see the previous entries)

## 2026-12-16 11:56 | BUILD | T1 start time on pool entries
- Did: `Core/Data/Challenges.lua`: `Challenges.UNSCHEDULED` (2100-01-04 00:00 UTC, a Monday), `live(pool, weekStart)`
  skips WEEKLY/ACTIVE entries whose `from` is later than the week's Monday; `WeekSet` passes it. `tests/test_challenges.lua`:
  "pools are valid" allows `from` (a Monday 00:00 UTC) on every pool; new test "an entry with a later start leaves
  earlier weeks untouched" (weeks -2..60 unchanged with UNSCHEDULED entries; with `from` = 2027-W01 the week before keeps
  its set, from W01 on 14 weekly / 5 runs)
- Result: rotation test unchanged and green
- Evidence: `luajit tests/run.lua` -> 687 passed, 0 failed (baseline 686)
- Next: T7 probe

## 2026-12-16 11:56 | DEVIATION | Probe command name and place
- Did: the probe is `/ggd ch probe on|off` in `UI/ChallengeDev.lua` (dev-only file, already in both TOCs) instead of
  `/ggd chprobe`; it also keeps its lines in `db.challengeProbe` so the results can be read from disk
- Result: spec.md Design and T7 updated
- Evidence: spec.md
- Next: deploy

## 2026-12-16 11:56 | BUILD | T7 probe code, deployed
- Did: `/ggd ch probe on|off`: LOOT_OPENED (IsFishingLoot, auto loot), UNIT_HEALTH player once a second (values, type,
  secret), PLAYER_DEAD/ALIVE/UNGHOST (UnitIsFeignDeath), hooksecurefunc JumpOrAscendStart (moving, IsFalling, position),
  ENEMY_KILLED (target level/classification/type) and a dead target without ENEMY_KILLED (critters)
- Result: suite green; deployed (`python tools/pipeline/deploy.py guildgames` -> GuildGames-Dev: 121 files, 2 written)
- Evidence: 687 passed, 0 failed
- Next: BLOCKED on the user's in-game probe run (verify.md checklist), which the user moved to the end of the chain;
  then write the answers to docs/api-findings.md. T12 at release. The probe-dependent features 167, 168, 169, 171,
  172 need the probe answers first (user decides: run the probe now, or build them on assumed APIs).

## 2026-12-16 12:57 | NOTE | 166, 170 and 172 built (unscheduled)
- Did: `swim500`, `duels10` and `lvl1kill20` appended to WEEKLY with `from = Challenges.UNSCHEDULED`; 172 built ahead
  of probe P5 (its wording holds either way; P5 now only decides the doc note on critters and one-hit kills)
- Result: built so far: 162-166, 170, 172 (all verifying); no week changes
- Evidence: `luajit tests/run.lua` -> 702 passed, 0 failed
- Next: probe-dependent 167, 168, 169, 171 (probe run or assumed APIs, user decides); the probe run and in-game checks
  at the end of the chain; T12 at release

## 2026-12-16 13:04 | NOTE | 167 built (unscheduled)
- Did: `fish20` appended to WEEKLY with `from = Challenges.UNSCHEDULED`, built before probe P1 on `IsFishingLoot()`
- Result: built so far: 162-167, 170, 172 (all verifying); no week changes; a failed P1 drops `fish20` before T12
- Evidence: `luajit tests/run.lua` -> 704 passed, 0 failed
- Next: probe-dependent 168, 169, 171; the probe run and in-game checks at the end of the chain; T12 at release

## 2026-12-16 13:09 | NOTE | 168 built (unscheduled)
- Did: `closecall5` appended to WEEKLY with `from = Challenges.UNSCHEDULED`, built before probe P2 on `UnitHealth`
- Result: built so far: 162-168, 170, 172 (all verifying); no week changes; a failed P2 drops `closecall5` before T12
- Evidence: `luajit tests/run.lua` -> 706 passed, 0 failed
- Next: probe-dependent 169, 171; the probe run and in-game checks at the end of the chain; T12 at release

## 2026-12-16 13:17 | NOTE | 169 built (unscheduled)
- Did: `untouch` appended to WEEKLY with `from = Challenges.UNSCHEDULED`, built before probe P3 on `PLAYER_DEAD`
- Result: built so far: 162-170, 172 (all verifying); no week changes; a failed P3 changes 169's doc or drops `untouch`
- Evidence: `luajit tests/run.lua` -> 709 passed, 0 failed
- Next: 171 (probe P4); the probe run and in-game checks at the end of the chain; T12 at release

## 2026-12-16 13:21 | NOTE | 171 built (unscheduled); all ten built
- Did: `rush_hop` appended to ACTIVE with `from = Challenges.UNSCHEDULED`, built before probe P4 on a hook on
  `JumpOrAscendStart`; `/ggd ch add <runID>` sets this week's run in the dev database
- Result: built: 162-172 (all verifying); no week changes
- Evidence: `luajit tests/run.lua` -> 711 passed, 0 failed
- Next: the probe run (`/ggd ch probe on`, P1-P5) and the in-game checks of 162-172; drop any entry whose probe fails;
  then T12 (one `from` for all, rotation lists, simulator shots, CHANGELOG) at release

## 2026-12-17 22:31 | BLOCKED | probe run and in-game checks of 162-172 handed to the user
- Did: deployed (GuildGames-Dev: 121 files, 0 written, 0 removed; the copy was already current); no probe lines
  from `/ggd ch probe on` on disk yet (db.challengeProbe only holds an older jumps/kills probe)
- Result: waiting on the user's run: `/ggd ch probe on`, P1-P5, then the checklists of 162-172 with `/ggd ch add <id>`
- Evidence: SavedVariables GuildGames-Dev.lua, challengeProbe has only the jumps/kills keys
- Next: read db.challengeProbe after a logout/reload, write P1-P5 into docs/api-findings.md and verify.md R3; drop or
  adjust any entry whose probe fails (DEVIATION); then the 162-172 verify rows

## 2026-12-26 20:09 | BUILD | T12 start prepared, release step split off as T13
- Did: `Challenges.SECOND_START` is the one start of all eleven entries (still UNSCHEDULED); rotation test on a trial Monday; shots of all rows EN/DE; German line "Verlass deine Gruppe ..." shortened, it was cut off
- Result: names, rewards and progress fit in both languages; no released week changes
- Evidence: suite: 105 files, 995 passed, 0 failed, balance 1 passed, 0 failed; evidence/new-rows-en1/en2/de1/de2.webp; "GuildGames-Dev: 141 files, 2 written, 0 removed"
- Next: user: probe run (`/ggd testprobe 1`) and a start Monday; then T13 at the release
