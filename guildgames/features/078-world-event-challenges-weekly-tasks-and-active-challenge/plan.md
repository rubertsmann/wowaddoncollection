# 078 Challenges Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A seventh GuildGames game, Challenges: 4 rotating weekly tasks (goal or best-of) plus one timed active run per ISO week, solo only, synced in the game record, ranked and paid in AzeCoin, loudly announced.

**Architecture:** All rules live in a new pure module `Core/Data/Challenges.lua` (pools, rotation, counting, run state machine, section, ranking, payout), tested offline. A thin client file `Core/Game/ChallengeTracker.lua` reads WoW events through `Core/Game/Api.lua` and forwards them. UI: a Challenges panel and progress overlay inside the window, a banner/countdown/HUD on UIParent, and a new bottom bar that takes over the AzeCoin balance and wallet.

**Tech Stack:** Lua 5.1 (WoW Forever, interface 16001), offline suite `luajit tests/run.lua` (run from `guildgames/`), simulator `tools/wow-sim.ps1` (monorepo root) for layout.

**Spec:** [spec.md](spec.md) (R1-R16, Decisions). Read it with this plan. The feature log is [log.md](log.md); every task ends with a log entry (feature-workflow format) and ticks its `T*` box in spec.md.

## Global Constraints
- Protocol becomes **2.2** (`PROTOCOL_MINOR = 2`), additive; store schema stays **4**.
- Ids: `%a[%w_]*`, at most 16 bytes, never `run`; pools are append-only, retire with `retired = true`.
- Rotation start week `2026-W50` (Monday 2026-12-07 00:00 UTC = server time `1796601600`); `WEEKLY_COUNT = 4`, 1 active a week.
- Nothing counts while `IsInGroup(LE_PARTY_CATEGORY_HOME)` or `IsInGroup(LE_PARTY_CATEGORY_INSTANCE)` is true.
- Goal reward at most 60 AzeCoin; best-of podium 60/40/25; active podium 150/100/60 (user decision); ledger kind `challenge`, outside `DAILY_WIN_CAP`.
- Kills count as `Catcher.CheckKill` counts them today, tap-denied included; travel forms count as on foot (user decisions).
- `CHAIN_WINDOW = 1.0` s, `FOOT_SAMPLE = 0.5` s, `FOOT_JUMP_CAP = 15` yd per sample, `STRETCH_IDLE = 3` s, `COUNTDOWN = 3` s, run `duration` 300 s, `MAXIMUM_TALKED = 500` per week, `MAXIMUM_TASKS = 16` per week, 3 weeks kept, record write at most every 30 s (at once on completion, run start, run end).
- Window 300 x 420, stage 300 x 376, `BOTTOM_BAR_HEIGHT = 20`, bar content in x 40-278; seventh icon 26 x 20, switch ends at x 226, sidebar/close start at x 254.
- All WoW calls through `Core/Game/Api.lua`, secret-safe (`Api.NotSecret`). Only ids are stored/sent; all text through `Locales/enUS.lua` + `Locales/deDE.lua`.
- Code comments carry no feature/requirement/task ids or dates (`tests/test_comments.lua`).
- Commits only if the user asks; never push or tag.

## Review Focus
1. A group joined mid-run or during the countdown; a /reload mid-run; logout past `endsAt`; a run across the Monday reset: the run ends exactly once, keeps its score, belongs to its start week, and a countdown cancel does not use the run. Pinned in Task 4 and Task 7.
2. A week rollover while online and while offline, a pool wrap, and a peer on a newer pool (unknown ids) all leave my frozen set and progress intact, and peers' unknown ids are skipped. Pinned in Tasks 2 and 5.
3. A portal, teleport, flight path, knockback or a dead/ghost run-back adds 0 yards and ends a stretch. Pinned in Task 3.
4. The same NPC talked to twice counts once; one AoE pull seen inside 1.0 s is one chain; kills while grouped do not count after leaving the group. Pinned in Task 3.
5. 30 members completing at once: banners queue (cap 10, then "+N more"), my client never posts chat about others, and each payout is paid once across /reloads. Pinned in Tasks 5 and 8.

---

### Task 0: In-game probe first (done 2026-12-06, see probe.md)
Throwaway `/ggd ch ...` commands in `UI/ChallengeProbe.lua` (dev build only) record the real client data; steps and
the results table are in [probe.md](probe.md). After the user ran it: read `GuildGamesDevDB.challengeProbe.lines`,
fill probe.md Results, update spec.md Decisions (jump cap, chain window, footDistance kept or replaced, deDE family
names, guild chat), then delete `UI/ChallengeProbe.lua` and its TOC line, redeploy, suite green, and start Task 1.

### Task 1: `Boards` ranking made generic (spec T2)

**Files:**
- Modify: `Core/Data/Boards.lua` (`Boards.Ranking`)
- Test: `tests/test_boards.lua`

**Interfaces:**
- Produces: `Boards.RankRows(records: table<string,GameRecord>, valueOf: fun(gameRecord: table): number|nil, myName: string|nil) -> BoardRow[]` (positive values only, highest first, ties by `nameRaw`, `rank` 1..n). `Boards.Ranking(records, boardID, periodKey, myName)` keeps its signature and calls `RankRows`.

- [ ] **Step 1:** Add test `"boards: RankRows ranks by any value getter, skips nil and 0"`: three records with `x = 5`, `x = 5`, `x = 0` and one with no `x`; `RankRows(records, function(r) return r.x end, "B-R")` returns 2 rows, names in order `A-R`, `B-R`, ranks 1, 2, `rows[2].mine == true`.
- [ ] **Step 2:** `luajit tests/run.lua`: the new test fails (`RankRows` is nil).
- [ ] **Step 3:** Implement `RankRows`; rewrite `Ranking` on it.
- [ ] **Step 4:** `luajit tests/run.lua` passes with every existing boards test green (308 passed).
- [ ] **Step 5:** Tick T2, log entry `BUILD`.

### Task 2: Pools, rotation, frozen week state, persisted sanitizer (spec T1, part 1)

**Files:**
- Create: `Core/Data/Challenges.lua`
- Modify: `tests/run.lua` (`PURE_FILES`: `Core/Data/Challenges.lua` after `Core/Data/Boards.lua`), `GuildGames.toc` (same place), `Core/Game/Events.lua` (missing-modules list gets `Challenges`), `Core/Data/Store.lua` (call `Challenges.SanitizePersisted(caught)` where `Boards.SanitizePersisted` is called), `Locales/enUS.lua`, `Locales/deDE.lua` (pool names and descriptions)
- Test: `tests/test_challenges.lua` (new)

**Interfaces:**
- Produces (module `addon.Challenges`):
  - Constants in Global Constraints, plus `START_WEEK = "2026-W50"`.
  - `Challenges.WEEKLY`, `Challenges.ACTIVE`: arrays of `ChallengeEntry { id, metric: "kills"|"multikill"|"npcTalk"|"footDistance", kind: "goal"|"best"|"run", target?: integer, maximum: integer, reward?: integer (base units, goal), rewards?: {integer,integer,integer} (best/run), duration?: integer, filter?: { family?: string (key of FAMILIES), types?: integer[], classes?: table<string,true> }, stretch?: true (footDistance best), name: string, description: string (Text keys), retired?: true }`. Content = the spec's starting pool table (12 weekly in the spec's order, 4 active).
  - `Challenges.BY_ID: table<string, ChallengeEntry>` over both pools.
  - `Challenges.FAMILIES.bugs`: lowercase enUS + deDE names: `spider silithid wasp scorpid ravager spinne wespe skorpid felshetzer` (deDE spelling is an in-game check, T12).
  - `Challenges.WeekIndex(weekKey: string) -> integer|nil` (weeks since `START_WEEK`, negative before it).
  - `Challenges.WeekSet(weekKey) -> { tasks: string[], active: string }|nil` (pure; live = non-retired entries in pool order; weekly start `(index * WEEKLY_COUNT) mod #live`, take 4 with wrap; active `live[index mod #live + 1]`; Lua `%` on negative index gives a positive result, keep it).
  - `Challenges.State() -> ChallengesState` (`caught.challenges` from `addon.AzeCaught.State()`, filled lazily: `weeks = {}`, `paid = {}`, `run = nil`).
  - `Challenges.Week(weekKey) -> WeekState` (`{ tasks, active, progress = {}, done = {}, talked = {}, talkedCount = 0, chain = { count = 0, last = -inf }, stretch = 0 }`; frozen from `WeekSet` on first call; prunes `weeks` to the 3 newest keys).
  - `Challenges.SanitizePersisted(caught) -> repaired: boolean` (absent = no change; unknown week keys, ids not in `BY_ID`, non-integer values, `talked` over 500, bad paid keys `"<id>:<weekKey>"`, a bad `run` each dropped alone).

- [ ] **Step 1: Write the failing tests** in `tests/test_challenges.lua` (same shape as `tests/test_boards.lua`: `fresh(harness)` with `now = 1796601600`):
  - `"challenges: week index counts from 2026-W50 across the year end"`: `WeekIndex("2026-W50") == 0`, `"2026-W53" == 3`, `"2027-W01" == 4`, `"2026-W49" == -1`, `WeekIndex("x") == nil`.
  - `"challenges: rotation takes 4 weekly in series and wraps; active wraps every 4"`: W50 tasks `bugs20 beasts50 multikill talk15`, W51 `elites10 walk2000 longwalk kills100`, W52 `undead30 humans40 rares3 walk5000`, W53 equals W50; active W50 `rush_kills`, W51 `rush_talk`, W52 `rush_walk`, W53 `rush_multi`, 2027-W01 `rush_kills`; W49 is a valid set too.
  - `"challenges: a retired entry is skipped and the pool still fills a week"`: set `BY_ID.talk15.retired = true`, W50 tasks are `bugs20 beasts50 multikill elites10`.
  - `"challenges: pools are valid"`: every id matches `^%a[%w_]*$`, `#id <= 16`, `id ~= "run"`, unique; goal has `target` and `reward <= 60 * 10000`; best/run have 3 `rewards`; run has `duration`; each pool has >= 4 / >= 1 live entries; every `name`/`description` exists in enUS and deDE.
  - `"challenges: the week set is frozen once seen"`: `Week("2026-W50")`, then retire `bugs20`, `Week("2026-W50").tasks[1] == "bugs20"`.
  - `"challenges: only the 3 newest weeks are kept"`: touch W50..W53, `weeks` has W51..W53.
  - `"challenges: garbage in the saved state is dropped alone"` (RF2): `SanitizePersisted` with an unknown week key, unknown id in progress, `progress.bugs20 = "x"`, `paid = { ["nope:2026-W50"] = 1, ["bugs20:2026-W50"] = 20000 }`, `run = 5`: returns true, keeps the valid paid mark and the valid week, drops the rest; `SanitizePersisted({})` returns false.
- [ ] **Step 2:** Run the suite: the new tests fail (module missing).
- [ ] **Step 3:** Implement the module part above; wire PURE_FILES, TOC, Events list, Store load call, locale lines (`Text["Kill 20 bugs"]` style keys, deDE translations).
- [ ] **Step 4:** Suite green; `tests/test_load.lua` still loads the TOC.
- [ ] **Step 5:** Tick T1 (partial: note it in the log), log entry.

### Task 3: Counting rules (spec T1, part 2: R3, R4, R5, R8)

**Files:**
- Modify: `Core/Data/Challenges.lua`
- Test: `tests/test_challenges.lua`

**Interfaces:**
- Consumes: Task 2 (`Week`, `BY_ID`, `FAMILIES`), `addon.Wallet.Earn(myName, amount, "challenge", now, note)`.
- Produces:
  - `Challenges.Matches(entry, details) -> boolean` (`details = { type: integer|nil, family: string|nil, cls: string|nil }`; family compared lowercased against `FAMILIES[filter.family]`; a missing detail never matches a filter that needs it).
  - `Challenges.FootStep(foot: table, sample: { x: number|nil, y: number|nil, map: integer|nil, clock: number, onFoot: boolean, afterLoading: boolean }) -> yards: number, broken: boolean`. Keeps the last position in `foot`. 0 yards and `broken = true` when: no position, not on foot, map changed, `afterLoading`, or the step is over `FOOT_JUMP_CAP`. `foot.still` adds up time with a step under 0.1 yd; `still >= STRETCH_IDLE` gives `broken = true`.
  - `Challenges.Note(myName, metric: "kills"|"npcTalk"|"footDistance", amount: number, details: table, now: integer, clock: number, grouped: boolean) -> ChallengeEvent[], changed: boolean`. `ChallengeEvent = { kind: "completed"|"runEnded", id: string, week: string, value: integer }`. Grouped: returns `{}`, false. One event updates the current week (`Games.PeriodKey(now)`) and, while `State().run.state == "running"` and `now < endsAt`, the run. `kills` also drives `multikill` (chain by `clock`, `details` carries no clock). `npcTalk` details `{ npc = integer }`, distinct per week and per run, the week set capped at 500. `footDistance` details `{ broken = boolean }`: goal tasks add `amount`; `stretch = true` best tasks keep the longest run of unbroken samples. A goal task that reaches `target` is marked done and capped, pays its `reward` once (paid mark `"<id>:<week>"`, ledger note `"<id> <week>"`), and returns a `completed` event. Best-of values keep the week's maximum (capped at `maximum`), no event.

- [ ] **Step 1: Write the failing tests:**
  - `"challenges: nothing counts while grouped and nothing catches up"` (R3, RF4): in W50, 5 grouped kills with `type = 1`, then 1 solo kill with `type = 1`: `Week("2026-W50").progress.beasts50 == 1`.
  - `"challenges: bug family filter in enUS and deDE, type and class filters"`: `Matches(BY_ID.bugs20, { family = "Spider" })`, `{ family = "Spinne" }` true; `{ family = "Wolf" }`, `{}` false; `Matches(BY_ID.elites10, { cls = "rareelite" })` true, `{ cls = "normal" }` false; `Matches(BY_ID.beasts50, { type = 1 })` true.
  - `"challenges: a goal completes once, is capped and pays once"` (R4): 25 bug kills, one `completed` event for `bugs20`, `progress.bugs20 == 20`, wallet balance +40 AzeCoin, one ledger entry kind `challenge` note `"bugs20 2026-W50"`; a /reload equivalent (re-run `SanitizePersisted`, 1 more kill) pays nothing.
  - `"challenges: multikill chains kills seen within 1.0 s"` (RF4): kills at clock 10.0, 10.9, 11.8, 13.0, 13.5: best `multikill` 3.
  - `"challenges: talking to the same NPC twice counts once; at most 500 a week"` (RF4).
  - `"challenges: foot distance drops jumps, mounts, map changes and the first sample after loading"` (RF3): samples 10 yd, 10 yd, 40 yd (jump), `onFoot = false`, map change, `afterLoading`: total 20, each bad sample `broken`.
  - `"challenges: a stretch ends after 3 s still; best keeps the longest"`: stretch 30 yd, 6 still samples (3 s), stretch 20 yd: `progress.longwalk == 30` (use a W51 time).
- [ ] **Step 2:** Run: fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Suite green.
- [ ] **Step 5:** Log entry.

### Task 4: Active run state machine (spec T1, part 3: R6, R7)

**Files:**
- Modify: `Core/Data/Challenges.lua`
- Test: `tests/test_challenges.lua`

**Interfaces:**
- Produces:
  - `Challenges.CanStart(now, grouped) -> ok: boolean, reason: "grouped"|"running"|"done"|nil` (`done` = a run already exists for the week).
  - `Challenges.Start(myName, now, grouped) -> boolean`: creates `State().run = { id, week, startedAt = now, endsAt = now + duration, score = 0, state = "running", talked = {}, chain = {...}, stretch = 0 }`. The 3 s countdown is the tracker's (Task 7); `Start` is called only at "go", so a cancelled countdown never creates a run.
  - `Challenges.Tick(now, grouped) -> ChallengeEvent|nil`: a running run with `now >= endsAt` or `grouped` becomes `state = "done"`, returns `{ kind = "runEnded", id, week, value = score }` exactly once. Used at login (resume) and by the tracker's tick and group events.
  - `Challenges.RunOf(weekKey) -> run|nil` (the run whose `week` is `weekKey`).

- [ ] **Step 1: Write the failing tests** (RF1):
  - `"challenges: one run a week; grouped start refused"`: `CanStart(now, true) == false, "grouped"`; start; `CanStart` gives `"running"`; after end `"done"`; next week true.
  - `"challenges: a run counts only inside its timer and ends once"`: kills at +10 s and +299 s count, +301 s does not; `Tick(now + 300)` returns `runEnded` with value 2, the second `Tick` returns nil.
  - `"challenges: joining a group ends the run with the score so far"`.
  - `"challenges: a /reload mid-run resumes; a login past the end time ends it"`: keep `State()`, run `SanitizePersisted`, `Tick(now + 100, false)` nil and run still running; `Tick(now + 900)` ends it.
  - `"challenges: a run across the Monday reset belongs to its start week; its kills count for the new week's tasks"`: start Sunday 23:58 UTC, kill at Monday 00:01: `run.week` is the old key, the score 1, the new week's weekly progress counts the kill.
- [ ] **Step 2:** Run: fail. **Step 3:** Implement. **Step 4:** Green. **Step 5:** Log.

### Task 5: Record section, protocol 2.2, ranking, payout, ledger text (spec T5, T1 part 4: R5, R7, R10, R15)

**Files:**
- Modify: `Core/Data/Challenges.lua`, `Core/Data/Games.lua` (`Games.Sanitize`: `challenges` sanitized and dropped alone like `boards`; `NON_PLAY_SECTIONS.challenges = true`; `GameRecord` doc field), `Core/Base/Init.lua` (`PROTOCOL_MINOR = 2`, comment), `tests/run.lua` (`PROTOCOL_MINOR = 2`), `tests/test_load.lua:86` (pin 2), `Core/View/Model.lua` (`ledgerText`: kind `challenge`), `docs/protocol.md` (section), locales
- Test: `tests/test_challenges.lua`, `tests/test_games_sync.lua`, `tests/test_wallet.lua`

**Interfaces:**
- Consumes: `Boards.RankRows`, `Boards.Ended`, `Boards.PAID_DAYS`, `Games.SetSection`.
- Produces:
  - `Challenges.BuildSection(now) -> table` `{ [weekKey] = { [taskID] = value, run = { id, s, f } } }` from local state (3 weeks, values > 0 only).
  - `Challenges.SanitizeSection(section, horizon) -> table|nil` (spec R15 allow-list rules).
  - `Challenges.Publish(myName, now, force: boolean) -> boolean` (at most every 30 s unless `force`; returns true when a new rev was stored; the caller fires `GAMES_CHANGED`).
  - `Challenges.Ranking(records, id, weekKey, myName) -> ChallengeRow[]` (`BoardRow` plus `running: boolean` for run rows; for the active id reads `run.s` where `run.id == id`).
  - `Challenges.Payout(myName, records, now) -> { id, week, kind: "best"|"run", rank: integer|nil, amount: integer }[]` (each ended week of mine, best-of ids and my run, once; paid mark `"<id>:<week>"`, ledger note `"<id> <week> #<rank>"`; paid marks older than `PAID_DAYS` dropped).
  - `Challenges.PeerCompletions(records, myName, seen: table) -> { name, id, week, kind: "goal"|"run" }[]`: a goal at its target or a run with `f = 1` that `seen` did not know; the first sight of a member fills `seen` silently.
  - Ledger text: `Text["Challenge {name} done"]`, `Text["Challenge {name}: place {rank}"]`; unknown id: `Text["Challenge"]`.

- [ ] **Step 1: Write the failing tests:**
  - `test_challenges`: `"challenges: section round trip and garbage dropped alone"` (unknown week, unknown id, value `1.5`, value over `maximum`, `run = "x"`, 17 ids, a future week, a non-table section -> nil) (RF2).
  - `"challenges: publish waits 30 s unless forced"`.
  - `"challenges: best-of and run podiums paid once after the week ended"` (RF5): 30 peers, me 2nd on `multikill`; `Payout` before `Boards.Ended` pays nothing; after: 40 AzeCoin once; a second `Payout` and a `SanitizePersisted` round pay nothing; active run 1st pays 150.
  - `"challenges: a running run is ranked and marked running"`.
  - `"challenges: peer completions are announced once, first sight is silent"` (RF5).
  - `test_games_sync`: `"sync: a 2.2 challenges section survives Games.Sanitize; a bad one is dropped and the record stays"`.
  - `test_wallet`: `"wallet: challenge ledger lines name the task and the place"`.
- [ ] **Step 2:** Run: fail. **Step 3:** Implement. **Step 4:** Green (protocol pin updated). **Step 5:** Tick T5, log.

### Task 6: Api reads (spec T3)

**Files:**
- Modify: `Core/Game/Api.lua`
- Test: `tests/test_load.lua`

**Interfaces:**
- Produces (each pcall + `NotSecret`, never raises):
  - `Api.IsGrouped() -> boolean` (`IsInGroup(LE_PARTY_CATEGORY_HOME)` or `IsInGroup(LE_PARTY_CATEGORY_INSTANCE)`; a hidden/missing value reads as false only when `IsInGroup` is missing; a secret reads as true, so an unknown state never counts).
  - `Api.PlayerPosition() -> x: number|nil, y: number|nil, mapID: integer|nil` (`UnitPosition("player")`: y, x, z, instanceID; nil in instances via `Api.InInstance()` or when secret).
  - `Api.MovementState() -> { onFoot: boolean }` (false when `IsMounted()`, `UnitOnTaxi("player")`, `UnitInVehicle("player")`, `IsFlying()`, `IsSwimming()` or `UnitIsDeadOrGhost("player")`; an unreadable value counts as not on foot).
  - `Api.NpcID(unit) -> integer|nil` (only `Creature-`/`Vehicle-` GUIDs, via `AzeCaught.NpcIDFromGuid`).
  - `Api.SendGuildChat(text) -> boolean` (`SendChatMessage(text, "GUILD")` in pcall; refused in combat `InCombatLockdown()`).
  - `Api.InCombat() -> boolean`.
- [ ] **Step 1:** Tests in `test_load.lua` with stubbed globals: grouped/solo/secret, position nil in an instance, a `Player-` GUID gives nil npc id, mounted is not on foot, guild chat refused in combat.
- [ ] **Step 2-4:** fail, implement, green. **Step 5:** Tick T3, log; add a `BLOCKED` log line for the `/dump UnitPosition("player")` outdoor check (user, T12).

### Task 7: ChallengeTracker and the kill hook (spec T4, R6, R7, R11 sending side)

**Files:**
- Create: `Core/Game/ChallengeTracker.lua` (TOC after `Core\Game\Catcher.lua`, before `Events.lua`)
- Modify: `Core/Game/Catcher.lua:183-191` (`CheckKill` fires `addon.Events.Fire("ENEMY_KILLED", npcID, Api.Clock())` after `NoteKill` counted), `Core/Game/Events.lua` (call `ChallengeTracker.Start()` at PLAYER_LOGIN; `ChallengeTracker` in the missing-modules list)
- Test: `tests/test_load.lua`

**Interfaces:**
- Consumes: Tasks 3-6.
- Produces (`addon.ChallengeTracker`):
  - `Start()`: subscribes to `ENEMY_KILLED`, GOSSIP_SHOW / QUEST_GREETING / QUEST_DETAIL / MERCHANT_SHOW / TRAINER_SHOW, GROUP_ROSTER_UPDATE / GROUP_JOINED, PLAYER_ENTERING_WORLD (marks `afterLoading`), PLAYER_REGEN_ENABLED (flushes the held chat line); starts a 0.5 s ticker for foot samples; every 1 s `Challenges.Tick`; every 60 s `Challenges.Payout` (prints podium lines like `Catcher.RunPayout`) and `PeerCompletions`.
  - `BeginCountdown()`: refused when grouped / `CanStart` false (prints the reason); fires `CHALLENGE_COUNTDOWN` with 3, 2, 1, 0 a second apart; grouped meanwhile cancels (`CHALLENGE_COUNTDOWN` with `nil`), at 0 calls `Challenges.Start`.
  - Kill details for `Note`: the AZEcaught collection entry of the npc (`AzeCaught.State().collection[npcID]`: `st.type`, `st.family`, `cls`).
  - Internal events it fires: `CHALLENGES_CHANGED`, `CHALLENGE_COMPLETED(event)`, `CHALLENGE_PEER(list)`.
  - Guild chat line `Text["[GuildGames] {name} completed {task}!"]` for my completions and my finished run, held while `Api.InCombat()`, at most one per 10 s, only when the `chat` toggle is on.
- [ ] **Step 1:** Tests in `test_load.lua` (stubbed client): a kill through `CheckKill` reaches `Note`; gossip with an `npc` unit counts; foot samples 0.5 s apart add up; a group join mid-run ends it (`runEnded` once); a group join during the countdown cancels it and `CanStart` is still true; a completion in combat posts the chat line after PLAYER_REGEN_ENABLED, two completions within 10 s post one line, then the next.
- [ ] **Step 2-4:** fail, implement, green. **Step 5:** Tick T4, log.

### Task 8: Bottom bar, seventh game icon, banner/countdown/HUD, options toggles (spec T6, T7: R11, R12, R13)

**Files:**
- Modify: `UI/Window.lua` (`BOTTOM_BAR_HEIGHT = 20`, `mainFrame` 300 x 420, stage ends above the bar, `UI.ScaleForCorner` divides by `376 + 24 + 20`, `UI.BottomBar()` returns the bar frame spanning x 40-278), `UI/GamesTab.lua` (`GAME_ICONS.challenges = "Interface\\Icons\\Achievement_Quests_Completed_08"` or another existing icon the dev probe confirms; `switchOrder` appends `"challenges"`; saved `gameKey` accepted; balance text and wallet button move into `UI.BottomBar()`), `UI/AzeCaughtOptions.lua` (section "Challenges": chat, banner, sound toggles in `db.ui.challenges`, default on, via `Challenges.Settings()`)
- Create: `UI/ChallengeBanner.lua` (on UIParent: banner queue, countdown, run HUD)
- Test: `tests/test_games_ui.lua`

**Interfaces:**
- Consumes: `CHALLENGE_COUNTDOWN`, `CHALLENGE_COMPLETED`, `CHALLENGE_PEER`, `CHALLENGES_CHANGED`.
- Produces: `ChallengeBanner.Push(text)` (one shown per 5 s, queue capped at 10, the rest summed into one `Text["+{count} more"]` line; peer names through `Utility.Escape`), `ChallengeBanner.ShowCountdown(n|nil)`, `ChallengeBanner.RefreshHud()`; `Challenges.Settings() -> { chat, banner, sound }`.
- [ ] **Step 1:** UI tests: `switchOrder()` ends with `"challenges"`; the bottom bar holds the balance; header buttons, close/sidebar buttons, move handle, builds button and grip do not overlap the bar content (rect checks on stub widgets); 30 `Push` calls leave 10 queued plus one "+20 more"; a disabled banner toggle shows nothing.
- [ ] **Step 2-4:** fail, implement, green.
- [ ] **Step 5:** Simulator: `powershell tools/wow-sim.ps1` (monorepo root) screenshots at scale 1.0 and 0.6 into `evidence/`; check no overlap and no clipped text. Tick T6, T7, log.

### Task 9: Challenges panel and progress overlay (spec T8: R12, R13)

**Files:**
- Create: `UI/ChallengesView.lua` (TOC after `UI\GamesTab.lua`)
- Modify: `UI/GamesTab.lua` (panel for `challenges`; sidebar: active ranking, Today/This week hidden), `Core/View/Model.lua` (`Model.ChallengeRows(myName, now) -> rows { id, name, progressText, fill: 0..1, rewardText, done }`, `Model.ChallengeTimeLeft(now) -> string` like "3d 4h", `Model.ChallengeProgressRows(records, id, weekKey, myName)`), locales
- Test: `tests/test_games_ui.lua`, `tests/test_games_model.lua`

**Interfaces:**
- Consumes: `Challenges.Week`, `Challenges.Ranking`, `ChallengeTracker.BeginCountdown`.
- Produces: `ChallengesView.Build(stage)`, `ChallengesView.Refresh()`, `ChallengesView.OpenProgress(id|nil)` (overlay like `buildWallet`; nil closes).
- [ ] **Step 1:** Tests: model rows for W50 show `14 / 20` and fill `0.7`, best-of shows `best 4 (#3)`, done tasks keep the check and fill 1; time left at Friday 20:00 UTC is `"2d 4h"`; the panel builds, a click on a task opens the overlay with every member sorted and my row marked; the Start button calls `BeginCountdown`; grouped shows the refusal text.
- [ ] **Step 2-4:** fail, implement, green.
- [ ] **Step 5:** Simulator shots (task list, overlay, active card states) into `evidence/`. Tick T8, T9 (locale completeness is checked by `test_store_and_locale.lua`), log.

### Task 10: Skill `guildgames-new-challenge` (spec T10, R9, R14)

**Files:**
- Create: `../.claude/skills/guildgames-new-challenge/SKILL.md` (monorepo root)

- [ ] **Step 1:** Write it: frontmatter `name`/`description` (trigger: add, change, retire or reward a challenge or a metric); pool entry fields; text keys + both locales; reward limits (goal <= 60, podiums); append-only order and `retired`; how to add a metric (tracker event in `ChallengeTracker`, solo gate is in `Note`, counting rule pure in `Challenges.lua`, Api read secret-safe); checks: `luajit tests/run.lua`, simulator.
- [ ] **Step 2:** Follow it to add a dummy weekly entry; suite green; revert the dummy.
- [ ] **Step 3:** Tick T10, log.

### Task 11: Docs and verification (spec T11, T12)

**Files:**
- Modify: `README.md`, `CHANGELOG.md` (under an unreleased 1.3.0 heading), `docs/status.md` if present, `docs/protocol.md` (done in Task 5, re-check), `features/078-.../doc.md`, `verify.md` (one row per R1-R16 and RF1-RF5 with its level), `features/INDEX.md` (status `verifying`)

- [ ] **Step 1:** Fill doc.md and the shared docs.
- [ ] **Step 2:** verify.md: OFFLINE rows name their test; everything the game must show stays `NOT-VERIFIED` with the exact in-game steps from spec T12 in the checklist.
- [ ] **Step 3:** Release block: `UI/ChallengeProbe.lua` must be gone (feature 080 R4/R5) before any release.
- [ ] **Step 4:** `luajit tests/run.lua` final line pasted into verify.md and the log; status `verifying`; last log entry says the in-game checks are next (user). No package, no release (memory: never package unreleased work).
