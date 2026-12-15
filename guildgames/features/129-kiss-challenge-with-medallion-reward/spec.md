# 129 Kiss challenge with medallion reward: spec

- Status: verifying
- Created: 2026-12-15
- Target version: next minor (1.13.0); must be released before 2026-12-16 00:00 UTC to be live "tomorrow"
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A weekly goal task "Kiss 15 NPCs" (a plain `/kiss` on a targeted NPC), live from 2026-12-16, paying 25 Heart Medallions (128).

## Requirements
- R1: New metric `kiss`: +1 when I use the kiss emote with no name after it while an NPC (creature/vehicle GUID; not a
  player, not a pet) is targeted. Each NPC counts once per week. Grouped: nothing counts (like every metric).
- R2: Task `kiss15` (`metric = "kiss"`, goal, target 15, podium `BEST_REWARDS`) is active from 2026-12-16 00:00 UTC,
  in the running week (W51, already frozen on every client) and every later week, as a 5th task outside the rotation.
  The rotation of the 4 normal tasks does not change.
- R3: Reaching the target pays 25 `heartMedallion` once (new goal field `items`), no AzeCoin; the 128 daily buy limit
  does not apply; a full stack gives what fits and the chat line says how many.
- R4: EN/DE task text; the task row shows "25 x [medallion icon]" as the reward; the panel has room for 5 rows and the
  active card stays inside the stage.
- R5: Older peers (1.12) skip the unknown task id in my record without dropping anything else.

## Non-goals
- Other emotes; kisses on players; changing the rotation.

## Design
- `Core/Data/Challenges.lua`: `METRICS.kiss`; new pool `Challenges.SPECIAL` (append only, `from` = start time) in
  `BY_ID`; `Challenges.Week(weekKey, now)` joins started specials into the week of `now` (also a frozen week; an ended
  week is never changed; at most `MAXIMUM_TASKS`); `kissed`/`kissedCount` per week (sanitized like `talked`);
  `scopeStep`/`nextValue` for `kiss`; `payGoal` pays `items` (and AzeCoin only when `reward > 0`), returns the count;
  the `completed` event carries `items`.
- `Core/Minigames/Items.lua`: `Items.Give(id, why, count)` gives up to the stack, returns how many were given.
- `Core/Game/Api.lua`: `Api.HookEmote(callback)` (hooksecurefunc on DoEmote; false without either function).
- `Core/Game/ChallengeTracker.lua`: `Tracker.OnEmote(token, target)` (KISS, empty target, `Api.NpcID("target")`);
  the hook is set in `Start`; `announce` prints the item line.
- `Core/View/Model.lua`: reward text "25 x |T icon|t"; `ChallengeRows` passes `now` to `Week`.
- `UI/ChallengesView.lua`: rows = `WEEKLY_COUNT + #SPECIAL` (5), row height 46 -> 40, `View.LayoutBottom()`.
- `UI/DungeonDev.lua`: reads the book count itself (Give returns the given count now).
- Data shape: additive `kissed`/`kissedCount` in a challenge week; `items` on a pool entry. Message shape: none (a
  record carries values per task id; unknown ids are skipped by `SanitizeSection`).

## Tasks
- [x] T1 (M): metric `kiss`, unique per NPC per week, special pool + join. Verify: test_challenges kiss tests.
- [x] T2 (M): item reward, `Items.Give` count, chat line. Verify: test_challenges + test_challenge_tracker reward line.
- [x] T3 (S): DoEmote hook + tracker. Verify: test_challenge_tracker "a plain /kiss ...", "no emote hook ...".
- [x] T4 (S): 5 task rows, reward text, layout bound. Verify: test_challenges_ui.
- [x] T5 (S): EN/DE, README, CHANGELOG. Verify: suite green.

## Review Focus
1. RF1: same NPC twice, a player, no target, "/kiss Name", another emote, grouped -> no count. Pinned by: T3, T1
2. RF2: paid once per week (paid mark), also after /reload. Pinned by: T1 (existing paid-mark tests cover reloads)
3. RF3: an older peer gets my kiss15 value -> skipped alone. Pinned by: T1 (SanitizeSection drops unknown ids)
4. RF4: the week W51 was frozen before the update -> it still gets kiss15 from Wednesday. Pinned by: T1
5. RF5: 5 rows + card overflow the 376 px stage. Pinned by: T4 (`LayoutBottom() <= STAGE_HEIGHT`)

## Cross-cutting checklist
- [x] Protocol: unchanged (task values per id; unknown ids skipped by older peers).
- [x] Stored data: additive `kissed` per week, sanitized; no `Store.SCHEMA` bump. A downgrade to 1.12 drops a saved
      week whose task list holds `kiss15` (its `cleanWeek` refuses unknown ids): that week's local progress restarts.
- [x] Trust model: peer values bounded by `maximum` as for every task.
- [x] Localization: texts via `Text[...]`, deDE added (the German text also says `/kiss`).
- [x] Load order: no new file.
- [x] Packaging: n/a.
- [x] UI layout: 5 rows of 40 px; card bottom 362 <= 376 (test).
- [x] 3D models: n/a.
- [x] Tests: see tasks.
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions
- 2026-12-15: reward 25 Heart Medallions, target 15 NPCs (user).
- 2026-12-15: balance note for the user: 25 medallions are worth 5000 AzeCoin in the shop and +25 hearts (= +25 TLevel)
  per week, more than 12 days of the daily buy limit; other goal tasks pay 30-60 AzeCoin. Kept as the user asked.
- 2026-12-15: "active tomorrow" (user) -> a special pool with a start time instead of a pool append: the running week is
  frozen on every client and an append would only shift unseen weeks (from a Monday). Start: 2026-12-16 00:00 UTC.
  The task stays in every later week until `retired = true` (the user can limit it).
- 2026-12-15: detection by a hook on `DoEmote` (language independent) instead of parsing `CHAT_MSG_TEXT_EMOTE` text.

## Open questions
- Does `/kiss` reach `DoEmote("KISS", "")` in WoW Forever, and does a German client accept `/kiss`? (needs: game)
- The task is only live for players who have the release with it by Wednesday: needs a release today. (needs: user)
