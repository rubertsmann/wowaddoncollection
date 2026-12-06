# 078 World event challenges (weekly tasks and active challenge): spec

- Status: verifying
- Created: 2026-12-06
- Target version: 1.3.0 (protocol 2.2 additive, schema 4 unchanged)
- Owner: claude
- Links: [plan](plan.md) | [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A new GuildGames "game", **Challenges**: every ISO week the guild gets a set of weekly tasks from a rotating pool
(goal tasks completed automatically, best-of tasks ranked) plus one timed **active challenge** that each player starts
once per week and that is ranked; finishing something is announced loudly, and anyone can open a task to see every
member's progress.

## Why (from the user)
Challenges are solo play next to the existing games: something to chase out in the world (kill, talk, walk) on your
own, with visible progress against the rest of the guild. Groups must not inflate results, so nothing counts in a group.

## Requirements
Pool and rotation
- R1: Two pools in data (`Core/Data/Challenges.lua`): the **weekly pool** and the **active pool**. Each entry has a stable
  id (`%a[%w_]*`, at most 16 bytes, never `run`), a metric (R8), an optional filter (creature family list / creature type
  id / classifications), a kind (`goal` with a `target`, `best`, or `run` for the active pool), a `maximum` (highest
  valid value, for the sanitizer), a reward (`goal`: one amount; `best`/`run`: places 1-3), `duration` (`run` only) and
  display text keys.
- R2: Each ISO week (`Games.PeriodKey`, the boards' week key, reset Monday 00:00 UTC) takes the next `WEEKLY_COUNT` (4)
  entries of the weekly pool in order and the next 1 entry of the active pool, wrapping to the start when a pool runs
  out (rule in Decisions: position from a fixed start week, retired entries skipped). The pick is a pure function of the
  week key and the pool, so every member on the same version sees the same set. A pool must hold at least
  `WEEKLY_COUNT` (weekly) / 1 (active) live entries (test).
- R3: A tracked event counts only while the player is **not in a group**: `IsInGroup(LE_PARTY_CATEGORY_HOME)` and
  `IsInGroup(LE_PARTY_CATEGORY_INSTANCE)` both false (party, raid, instance or follower group). Nothing counts while
  grouped; there is no catch-up afterwards.

Weekly tasks
- R4: Goal tasks (e.g. "kill 20 bugs") count up during the week. Reaching the target completes the task at once: the
  reward is paid once (AzeCoin, `reward <= 60`, ledger kind `challenge`, paid mark in `caught.challenges.paid`) and the
  completion is announced (R11). The count goes on past the target (up to the entry's `maximum`): when the week ends,
  the members at or past the target are ranked by their count and places 1-3 get the entry's `rewards` (60/40/25) on
  top, like a best-of task (paid mark `"<id>+:<weekKey>"`).
- R5: Best-of tasks (e.g. "highest multikill", "longest distance on foot in one go") keep the player's best value of the
  week. When the week ends they are ranked and paid like a weekly board (top 3 with the entry's own rewards,
  `Boards.PAY_DELAY` after the end, once per client, ties: higher value first, then name).

Active challenge
- R6: Once per ISO week a player may start the week's active challenge (button in the Challenges panel). Start is
  refused while grouped. A short countdown (3 s, "3, 2, 1, go") runs, then the timer (`duration`, default 300 s per
  pool entry). Only events inside the timer count; the score is the metric's value for the run. Joining a group during
  the countdown cancels the start and does not use up the week's run.
- R7: The run ends when the timer runs out or the player joins a group (the run stops; the score so far is final). A
  /reload or loading screen does not end it: the run is kept by its end time (server time, `GetServerTime`) and resumes
  counting if that time has not passed and I am not grouped (grouped at resume = stopped). A logout past the end time
  ends it with the score so far at the next login. The run belongs to the week it started in (a run across the Monday
  reset is ranked in the old week; its events count for the weekly tasks of the week they happen in). Each player gets
  one run per week; the score is ranked and paid like a weekly board (top 3, the entry's rewards).

Metrics (trackers)
- R8: First metrics, each a small tracker that reports `(metric, amount, details)` into Challenges:
  - `kills`: an enemy that fought me died, counted where `Catcher.CheckKill` counts it today (it had me on its threat
    list, its death was seen on a nameplate/target/softenemy/mouseover/focus unit, `AzeCaught.NoteKill` took it once
    per GUID; no combat log). So a kill whose unit I never see dead is not counted, and inside instances (GUIDs are
    secret) kills mostly do not count. Details come from the AZEcaught collection entry of that NPC id, already filled
    when it was noted: `st.type` (creature type id, 1 = Beast), `st.family` (the client's **localized** family name)
    and `cls` (classification). Filters: type by id; family by a data list holding the enUS **and** deDE names (like
    `AzeCaught.TYPE_NAMES`; "bugs" = Spider, Silithid, Wasp, Scorpid, Ravager); classification by a list.
  - `multikill`: the longest chain of kills where each kill is **seen** (`Api.Clock` at `CheckKill`) within
    `CHAIN_WINDOW` (1.0 s, in data) of the previous one; best-of.
  - `npcTalk`: distinct friendly NPCs (NPC id from the `npc` unit's GUID, `Creature-`/`Vehicle-` GUIDs only, so
    players and objects do not count) I opened a dialog with (GOSSIP_SHOW, QUEST_GREETING, QUEST_DETAIL, MERCHANT_SHOW,
    TRAINER_SHOW) this week / this run. The ids seen are kept locally (R16), at most 500 per week.
  - `footDistance`: yards moved on foot (not mounted `IsMounted`, not on a taxi `UnitOnTaxi`, not in a vehicle
    `UnitInVehicle`, not flying `IsFlying`, not swimming `IsSwimming`, not dead or a ghost `UnitIsDeadOrGhost`), from
    the player's own position (`UnitPosition("player")`, every 0.5 s); outside instances only (the client hides it
    there). A sample longer than `FOOT_JUMP_CAP` (15 yd per 0.5 s, about 4x base run speed) is dropped (portals,
    teleports, knockbacks), and so is the first sample after a loading screen. Goal tasks use the weekly total;
    best-of tasks the longest **stretch**: on-foot samples in a row, ended by 3 s without moving or any non-foot state.
  Every event is reported once and counts for the weekly tasks and, while a run is on, for the active run too. The
  counting rules above (chain window, jump cap, stretch end, distinct ids) live in pure code (`Core/Data/Challenges.lua`,
  clock and positions as parameters), so they are tested offline; the client file only reads and forwards.
- R9: A new metric needs one tracker plus pool entries; the skill `guildgames-new-challenge` (R14) describes both.

Guild view and announcements
- R10: My progress (weekly tasks and the active run score) is synced to the guild in my game record (R15), so every
  member can rank and display it.
- R11: Announcements, loud by default, each with its own toggle in the options:
  - my completion (goal task done, active run finished, a best-of new personal best is **not** announced): a guild
    chat line from me (`SendChatMessage` to GUILD, "[GuildGames] Name completed Kill 20 bugs!"), sent out of combat
    only (held until PLAYER_REGEN_ENABLED) and at most one per 10 s, plus banner and sound on my screen;
  - another member's completion, seen in their synced record: a banner at the top of my screen (also when the window is
    closed) and a sound, at most one banner per 5 s, queued (queue capped at 10, the rest summed in one "+N more").
  The toggles live on the options page (`UI/AzeCaughtOptions.lua`, account-wide `db.ui`); the guild chat line defaults off (opt-in), banner and sound default on.
- R12: Visual indicators: a task's progress bar fills and turns green on completion (check mark stays); while an active run
  is on, a small HUD (timer, score) shows on screen even with the window closed; the countdown is shown big in the
  screen centre. While a multikill challenge is on (a weekly multikill task or the multikill run), every counted kill
  shows "Multikill x<count> (best <n>)" with a bar draining over `CHAIN_WINDOW`: the player sees that the multikill
  is live and how long the next kill has to extend it; it hides when the window runs out. Player-facing texts say
  "multikill", never "kill chain".

UI
- R13: The Challenges game is a seventh icon in the game selector (appended after Survivor Dash; 26 x 20 like the
  others; the switch then ends at x 226, the sidebar/close buttons start at x 241: flat buttons grow to their label, measured in wow-ui-sim). The AzeCoin balance and its wallet
  (hover tooltip, click opens the wallet overlay) move from the header into a new **bottom bar** of the window
  (`BOTTOM_BAR_HEIGHT` 20): the window grows from 300 x 400 to 300 x 420, the stage keeps 300 x 376 and ends above the
  bar, and the bar's content sits between the move handle (x 2-18) and the maintainer builds button (x 22-36) on the
  left and the scale grip (x 282-298) on the right, i.e. in x 40-278. `UI.ScaleForCorner` counts the bar. Nothing
  overlaps (header icons, close/sidebar buttons, game area, move handle, builds button, grip). The window scales as a
  whole (`SetScale`), so overlap is checked once in the simulator at scale 1.0; scale 0.6 (`UI.MINIMUM_SCALE`) is
  checked for text that no longer fits.
  The Challenges panel shows: the active challenge card (name, start button / countdown / timer / my score and rank /
  "done this week"), a scrollable list of this week's tasks (icon, name, my progress `x / target` or my best, reward,
  done mark) and "new tasks in 3d 4h". A click on a task (or the active card) opens a **progress overlay** over the game
  area, like the wallet: every member with progress on it, sorted, scrollable, done marks, my row highlighted, close
  button. The sidebar leaderboard shows the active challenge ranking for the week (week only: the Today/This week
  buttons are hidden for this game).
- R14: A project skill `.claude/skills/guildgames-new-challenge/SKILL.md`: how to add a pool entry (fields, text keys,
  locale lines, reward limits, ordering in the rotation), how to add a metric/tracker (where the event comes from,
  solo gate, tests to add), and the checks (offline suite, simulator).

Data
- R15: Record section `challenges` (optional, protocol 2.2): `{ [weekKey] = { [taskID] = value, run = { id, s, f } } }`,
  current week and 2 previous weeks (at most 3 keys, like `Boards.MAXIMUM_WEEKS`; no week after the horizon's week).
  Weekly goal tasks store their count (past the target, up to `maximum`), best-of tasks their best; the active run's score is only
  in `run` (`id` the active entry, `s` score 0..its maximum, `f` finished 0/1). At most 16 task ids per week. Sanitized
  by allow-list: an unknown week key, unknown task id or non-integer / out-of-range value is skipped alone; a bad `run`
  is skipped alone; a non-table section drops only the section (the record stays). 2.1 peers drop the unknown section.
  Written by `Games.SetSection(me, "challenges", section, now)` (a new `rev`; the caller fires `GAMES_CHANGED`, which sends the coalesced HELLO): at
  most every 30 s while progress changes, at once on a completion, a run start and a run end (like the companion
  section's `Catcher.PublishSoon`; the boards are not rate-limited, they only write on a raised best).
- R16: Local state per character (`caught.challenges` in `Store.Character()`, next to `caught.boards`; absent = empty;
  re-validated on load): per week key (the same 3 weeks) the frozen set (task ids, active id), progress, completed ids
  and the distinct NPC ids talked to (R8); paid marks `paid["<id>:<weekKey>"] = day` (own table, **not**
  `caught.boards.paid`, whose sanitizer drops unknown board ids; dropped after `Boards.PAID_DAYS`); the active run
  (kept in its start week as `weeks[weekKey].run`: `id, week, startedAt, endsAt` in server time, `score, state` = running/done, its own talked set; chain
  /stretch state). A new week starts empty.

## Non-goals
- No group or raid challenges; no shared guild totals.
- No anti-cheat: the client is trusted (same as the boards).
- No combat log (forbidden on this client); no "who landed the killing blow".
- No officer tools to pick or edit challenges in game; the pool is code/data, edited through the skill.
- Best-of tasks do not announce personal bests (only goal completions and finished active runs are announced).

## Design
- `Core/Data/Challenges.lua` (new, pure, `addon.Challenges`): pools, `WeekSet(weekKey)`, `Note(metric, amount, details,
  now, grouped)`, the counting rules of R8 (chain, jump cap, stretch, distinct ids; clock/position as parameters), goal
  completion, best-of keeping, active run state machine (`Start`, `Tick`, `Stop`), `SanitizeSection`,
  `SanitizePersisted`, `Ranking(records, id, weekKey, me)`, `Payout(me, records, now)` reusing `Boards.Ranking` (made
  generic over a value getter, no behaviour change for boards), `Boards.Ended` and `Boards.PAY_DELAY`; own paid marks
  and rewards (R16, pool entry); progress rows for the overlay.
- `Core/Game/ChallengeTracker.lua` (new, client, `addon.ChallengeTracker`; not named `Challenges` to avoid two modules
  of one name): reads and forwards events. `kills`/`multikill` from an internal `ENEMY_KILLED(npcID, clock)` fired by
  `Catcher.CheckKill` after `AzeCaught.NoteKill` counted it; `npcTalk` on GOSSIP_SHOW / QUEST_GREETING / QUEST_DETAIL /
  MERCHANT_SHOW / TRAINER_SHOW (`Api.NpcID("npc")`); `footDistance` on a 0.5 s ticker reading `Api.PlayerPosition`
  and `Api.MovementState`; group state from `Api.IsGrouped` (GROUP_ROSTER_UPDATE / GROUP_JOINED stop a run); the
  record write (R15) and the payout check (every 60 s, like `Catcher.RunPayout`). It loads before `Core/Game/Events.lua`
  (which creates `addon.Events`), so it subscribes in a `Start` at PLAYER_LOGIN, not at load. Announcements: guild
  chat line, banner queue and sounds. All WoW calls through `Core/Game/Api.lua`.
- `Core/Game/Api.lua` (changed): `IsGrouped`, `PlayerPosition` (nil in instances or when secret), `MovementState`
  (mounted, taxi, vehicle, flying, swimming, dead/ghost), `NpcID(unit)` (GUID via `Api.UnitGuid` +
  `AzeCaught.NpcIDFromGuid`), `SendGuildChat`, each secret-safe like the existing reads. Creature type/family need no
  new read: `Api.UnitStats` already reads them into the collection entry (`st.type`, `st.family`).
- `Core/Game/Catcher.lua` (changed): fire `ENEMY_KILLED` from `CheckKill` once a kill counted.
- `Core/Game/Events.lua` (changed): `Challenges` in the missing-modules list.
- `Core/Data/Games.lua` (changed): `challenges` in `Games.Sanitize` (dropped alone) and in `NON_PLAY_SECTIONS`.
- `Core/Data/Boards.lua` (changed): `Ranking` generic over a value getter.
- `Core/Data/Wallet.lua`: unchanged (ledger kinds are free strings). `Core/View/Model.lua` (changed): ledger kind
  `challenge` in `ledgerText` (note `<id> <weekKey>` or `<id> <weekKey> #<rank>`), task rows, progress overlay rows,
  time-left text.
- `UI/GamesTab.lua` (changed): seventh game key `challenges` (switch order, icon, label, saved `gameKey` accepted);
  balance + wallet moved into the bottom bar.
- `UI/Window.lua` (changed): bottom bar (R13), window height, `ScaleForCorner`.
- `UI/AzeCaughtOptions.lua` (changed): the announcement toggles (R11).
- `UI/ChallengesView.lua` (new): panel, task list, progress overlay, active card; `UI/ChallengeBanner.lua` (new):
  banner, countdown and run HUD on UIParent.
- `Locales/enUS.lua`, `Locales/deDE.lua` (changed): every new string, pool names/descriptions.
- `Core/Base/Init.lua` (changed): `PROTOCOL_MINOR = 2`; `tests/run.lua` (harness `PROTOCOL_MINOR`, `PURE_FILES`) and the
  pin in `tests/test_load.lua` follow. `docs/protocol.md` (changed): the section.
- `GuildGames.toc` (changed): `Core/Data/Challenges.lua` after `Boards.lua`, `Core/Game/ChallengeTracker.lua` after
  `Catcher.lua` (before `Events.lua`), UI files after `GamesTab.lua`. `GuildGames-Dev.toc` is generated by
  `tools/deploy.ps1` (not edited, not tracked).
- `.claude/skills/guildgames-new-challenge/SKILL.md` (new, monorepo root).
- Data shape change: new record section (R15); new local `caught.challenges` (R16), absent = empty, schema unchanged.
- Message shape change: none besides the record section.

### Starting pool (my proposal, editable through the skill)
| Pool | id | Metric | Kind | Target | Reward |
|---|---|---|---|---|---|
| weekly | `bugs20` | kills, families = bugs (Spider/Spinne, Scorpid/Skorpid) | goal | 20 | 40 |
| weekly | `beasts50` | kills, type Beast | goal | 50 | 50 |
| weekly | `multikill` | multikill | best | - | 60/40/25 (= the boards' daily rewards) |
| weekly | `talk15` | npcTalk | goal | 15 | 30 |
| weekly | `elites10` | kills, classification elite/rare/rareelite | goal | 10 | 60 |
| weekly | `walk2000` | footDistance | goal | 2000 yd | 30 |
| weekly | `longwalk` | footDistance stretch | best | - | 60/40/25 |
| weekly | `kills100` | kills | goal | 100 | 60 |
| weekly | `undead30` | kills, type Undead | goal | 30 | 40 |
| weekly | `humans40` | kills, type Humanoid | goal | 40 | 40 |
| weekly | `rares3` | kills, classification rare/rareelite | goal | 3 | 60 |
| weekly | `walk5000` | footDistance | goal | 5000 yd | 50 |
| active | `rush_kills` | kills in 300 s | ranked | - | 150/100/60 |
| active | `rush_talk` | npcTalk in 300 s | ranked | - | 150/100/60 |
| active | `rush_walk` | footDistance in 300 s | ranked | - | 150/100/60 |
| active | `rush_multi` | multikill in 300 s | ranked | - | 150/100/60 |

Rotation of this pool: 12 weekly entries at 4 a week give **three sets** (W50: `bugs20`, `beasts50`, `multikill`,
`talk15`; W51: `elites10`, `walk2000`, `longwalk`, `kills100`; W52: `undead30`, `humans40`, `rares3`, `walk5000`),
then wrap. The 4 active entries repeat every 4 weeks.

Economy check (against the 071 baseline: ~2500 AzeCoin in ~17 days, ~1030 a week): goal tasks pay 120 (set A) or 150
(set B) a week to anyone who finishes them, about +12-15 %; best-of podiums add up to 60 per task; an active podium adds
60-150 (half a weekly board podium, user decision). A regular on the podium earns up to ~360 a week from challenges
(about +35 %).

### Layout sketch
```
[◧][caught][coin][slots][surv][dash][subway][chall]           [▸][x]
┌ ACTIVE: Kill rush (5:00) ─────────── [ Start ]  best: 34 (#2) ┐
│ This week                                     new in 3d 4h    │
│ ▣ Kill 20 bugs          ███████░░░ 14/20       40 ◎          ›│
│ ▣ Highest multikill     best 4 (#3)            60/40/25     ›│
│ ✓ Talk to 15 NPCs       ██████████ 15/15       30 ◎ done    ›│
│ ▣ Walk 2000 yd on foot  ███░░░░░░░ 640/2000    30 ◎          ›│
└───────────────────────────────────────────────────────────────┘
[✥][i]                  [◎ 1,240 AzeCoin]                     [⇲]
```
(`◧` minimal-view switch, `✥` move handle, `i` maintainer builds button, `⇲` scale grip; bottom row = the 20 px bar.)

## Approaches (decided 2026-12-06)
- A: every challenge as another board in `Boards.lua`. Least code, but boards are a fixed list while challenges rotate
  weekly, and goal tasks/announcements do not fit a best-value board.
- **B (picked): own Challenges module + trackers, reusing the boards' ranking and payout helpers.** Goal, best-of and the
  timed run fit; a new challenge is mostly data (what the skill is for). Costs a protocol minor bump.
- C: generic condition engine (event + filter + threshold in data). Most flexible, too much machinery for a pool of
  10-20, harder to test; multikill and distance still need code. Can grow out of B later.

## Tasks
- [ ] T1 (M): `Core/Data/Challenges.lua` pools, rotation, Note/goal/best, R8 counting rules, run state machine, sanitize
  (section and persisted), ranking, payout; `PURE_FILES` and the Events.lua missing-modules list. Verify:
  `tests/test_challenges.lua`.
- [x] T2 (S): `Boards.Ranking` generic; boards unchanged. Verify: `tests/test_boards.lua` still green.
- [x] T3 (M): Api reads (group, position, movement, npc id, guild chat), secret-safe. Starts with the position check
  (Decisions). Verify: `tests/test_load.lua` (stubbed client, secrets).
- [x] T4 (M): `Core/Game/ChallengeTracker.lua` + Catcher `ENEMY_KILLED`. Verify: `tests/test_load.lua` cases with
  stubbed events (kill, gossip with `npc` unit, position samples, group join mid-run).
- [x] T5 (S): record section, `NON_PLAY_SECTIONS`, protocol 2.2 (Init, harness, test pin), docs/protocol.md, ledger kind
  `challenge` in `Model.ledgerText`. Verify: `tests/test_games_sync.lua` + new adversarial cases,
  `tests/test_wallet.lua`.
- [x] T6 (M): announcements (guild chat out of combat, banner queue, sounds, toggles on the options page). Verify:
  tests + simulator screenshot.
- [x] T7 (M): bottom bar + balance/wallet move, seventh game icon, no overlap. Verify: simulator shots, two scales.
- [x] T8 (L): Challenges panel, task list, progress overlay, active card, countdown, run HUD, sidebar ranking.
  Verify: `tests/test_games_ui.lua` + simulator shots.
- [x] T9 (S): locales enUS/deDE. Verify: `tests/test_store_and_locale.lua`.
- [x] T10 (S): skill `guildgames-new-challenge`. Verify: add a dummy entry by following it, suite green, revert.
- [x] T11 (S): docs (README, CHANGELOG, docs/status.md, doc.md).
- [ ] T12 (M): in-game checks (only the game can tell): kills counted solo and not while grouped, a family filter on
  the deDE client, multikill chain on an AoE pull, npcTalk on gossip/quest/merchant/trainer, foot distance (walk,
  mount, taxi, portal, death run-back), a run across /reload and with a group invite accepted mid-run, the guild chat
  line, a peer's banner. Verify: verify.md entries with journal lines.

## Review Focus
1. RF1: joining a group mid-run or in the countdown, a /reload mid-run, logging out past the end time, a run across
   the Monday reset -> run stops/resumes/ends exactly once, score kept, in the right week. Pinned by: T1, T12.
2. RF2: week rollover while online and while offline; pool wraps; pool edited between versions (unknown ids from a
   newer peer are skipped, not shown broken). Pinned by: T1, T5.
3. RF3: teleport/portal/flight path/knockback/death-run-back do not add foot distance. Pinned by: T4.
4. RF4: the same NPC killed/talked to repeatedly, AoE pulls, kills while grouped then leaving the group. Pinned by: T4.
5. RF5: 30 members completing at once -> banners queue, no chat spam from my client about others, payout once. Pinned by: T1, T6.

## Cross-cutting checklist
- [ ] Protocol: additive 2.2, the optional `challenges` section; 2.1 peers drop it (allow-list copy).
- [ ] Stored data: schema 4 unchanged; `caught.challenges` absent = empty, sanitized on load like `caught.boards`
  (`Challenges.SanitizePersisted`).
- [ ] Trust model: client trusted (user decision); peer section sanitized by allow-list; peer names escaped in banners.
- [ ] Localization: only ids stored/sent; all text through the locale; guild chat line in the sender's language.
- [ ] Load order: see Design; Data before Game before UI; the tracker subscribes at PLAYER_LOGIN (Events.lua loads
  after it).
- [ ] Packaging: no new folders outside Core/UI; `tools/package.ps1` ships only TOC, Bindings, Core, Locales, UI, Libs
  and README, so `features/` and the skill stay out of the zip.
- [ ] Tests: `tests/test_challenges.lua` (rotation, wrap, solo gate, goal once, best-of, run state machine, sanitize
  garbage, payout once), tracker tests, UI test for the new game key and bottom bar.
- [ ] Docs: README, CHANGELOG, docs/status.md, docs/protocol.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-06 User: challenges are solo; nothing counts in a group.
- 2026-12-06 User: the active challenge is started by each player for themselves, once per week, timer-gated, with a
  short start countdown; it is ranked.
- 2026-12-06 User: weekly tasks are passive: goal tasks complete automatically; some are "highest amount / longest
  distance" and are ranked.
- 2026-12-06 User: "bugs" = a hand-made creature family list; the same filter mechanism serves future tasks.
- 2026-12-06 User: one pool, picked in series, looping back to the start.
- 2026-12-06 User: announcements loud, with a toggle.
- 2026-12-06 User: the Challenges entry is an icon in the game selector like the other games; the wallet moves to a
  bottom row; nothing may overlap.
- 2026-12-06 User: the client is trusted.
- 2026-12-06 User: the active challenge rotates through different tasks (kills, NPCs talked to, distance on foot, ...).
- 2026-12-06 User: goal task reward at most 60 AzeCoin.
- 2026-12-06 User: joining a group stops the active run.
- 2026-12-06 User: approach B.
- 2026-12-06 Claude: 4 weekly tasks + 1 active per week; 3 s countdown; 300 s run; one run per week; score up to the stop
  counts; best-of and active rankings paid via the boards' week mechanism (amounts in the pool table).
- 2026-12-06 Claude: foot distance outdoors only (position hidden in instances); swimming does not count; teleports cut
  by a speed cap.
- 2026-12-06 Claude: npcTalk counts distinct NPC ids; multikill chain = each kill within 1.0 s of the previous one.
- 2026-12-06 Claude: others' completions come from their synced record (up to ~1 min late), no new message type.
- 2026-12-06 Claude (builder check): the section also carries the active run state: `challenges[weekKey].run = { id, s,
  f }` (score, finished 0/1), so peers can tell a finished run from a running one; the live ranking shows running runs
  marked "running". Completions already in a record the first time I see it this session (login, a member seen for the
  first time) set a silent baseline; only changes after that are announced.
- 2026-12-06 Claude (builder check): rotation = position from a fixed start week (2026-W50) modulo the pool length;
  pools are **append-only** (never reorder or delete; retire an entry with `retired = true`, skipped by the rotation).
  A client freezes the week's set in `caught.challenges` the first time it computes it, so an update mid-week does not
  change its current tasks or drop progress; ranking is per challenge id, so peers on different versions still rank
  each id they share. The skill states these rules.
- 2026-12-06 Claude (builder check): keep 3 weeks (current + 2 previous) in the section and the local state, like the
  boards, so a member offline for a week is still paid.
- 2026-12-06 Claude (builder check): challenge rewards go through the wallet as ledger kind `challenge`, outside every
  game's `DAILY_WIN_CAP` (the cap limits wagered wins only).

- 2026-12-06 User: events during the active run also count toward the week's weekly tasks (both at the same time).
- 2026-12-06 Claude: until the position check below is done, footDistance is built behind a check: if
  `UnitPosition("player")` is nil outdoors, the three footDistance entries are replaced (fallback: distinct
  zones/subzones visited) before release. T3 starts with this check.
- 2026-12-06 Claude (review): others' completions arrive up to ~2 min late, not ~1 min (record write at most every 30 s,
  HELLO coalesced to 30 s, then WANTG/GAMES, GAMES at most once per version per minute).
- 2026-12-06 Claude (review): the active score lives only in `challenges[weekKey].run.s` (not also under its id);
  `run` is a reserved key, never a pool id; at most 16 task ids per week.
- 2026-12-06 Claude (review): the best-of reward 60/40/25 is the boards' daily reward (the old "week x0.2" gave 60/40/24).
- 2026-12-06 Claude (review): kill filters read type/family/classification from the AZEcaught collection entry
  (`st.type`, `st.family`, `cls`) instead of a new snapshot in `Catcher.NoteUnit`; the family list holds enUS and deDE
  names because `UnitCreatureFamily` returns a localized name; `elites10` also counts `rareelite`.
- 2026-12-06 Claude (review): foot distance details: jump cap 15 yd per 0.5 s sample, first sample after a loading
  screen dropped, dead/ghost does not count, a stretch ends after 3 s without moving or any non-foot state.
- 2026-12-06 Claude (review): the client file is `Core/Game/ChallengeTracker.lua` (`addon.ChallengeTracker`), loads before
  Events.lua and subscribes at PLAYER_LOGIN; counting rules stay pure in `Core/Data/Challenges.lua`.
- 2026-12-06 Claude (review): bottom bar 20 px, window 300 x 420, stage unchanged 300 x 376; overlap checked at scale
  1.0 (the window scales as a whole), text fit at 0.6.
- 2026-12-06 Claude (review): a group joined during the countdown cancels the start without using the run; a run
  belongs to its start week; run times are server time.
- 2026-12-06 Claude (review): my guild chat line goes out of combat only, at most one per 10 s; the banner queue is
  capped at 10.
- 2026-12-06 User: two pools (weekly + active), each in series and looping.
- 2026-12-06 User: weekly pool grown to 12 entries (three sets): `undead30`, `humans40`, `rares3`, `walk5000` added.
- 2026-12-06 User: active podium halved to 150/100/60.
- 2026-12-06 User: kills of tap-denied enemies count (as `CheckKill` today); travel form / Ghost Wolf / speed buffs
  count as on foot (they pass `IsMounted` and the jump cap).
- 2026-12-06 Probe (probe.md): `UnitPosition("player")` is readable outdoors and in combat, so footDistance is kept
  (no zones fallback); running is ~3.6 yd per 0.5 s, a short teleport gave 71 yd in one sample, so `FOOT_JUMP_CAP` 15
  stays; `LE_PARTY_CATEGORY_HOME/INSTANCE` = 1/2; GOSSIP_SHOW and MERCHANT_SHOW give a readable `npc` GUID (one
  innkeeper visit fires both, distinct ids needed); guild chat from the addon returned ok out of combat; client deDE.
- 2026-12-06 Probe: creature families are stored localized and exist only for tameable families on this client (no
  Wasp, Silithid or Ravager family): `bugs` = Spider/Spinne and Scorpid/Skorpid; `bugs20` is named "Kill 20 spiders or
  scorpids". `GetUnitSpeed` is secret in combat (not used).
- 2026-12-06 User accepted the probe data as enough; unmeasured items move to T12 (probe.md Accepted gaps).

- 2026-12-06 Claude (DEVIATION, build): no glow animation on completion: the bar turns green, fills and shows a check
  (R12 updated). The task list has 4 fixed rows without an icon (4 tasks fit, no scrolling needed). The header numbers
  in R13 are the simulator-measured ones (sidebar 241-265, close 269-298). Peer names in banners are escaped
  (`Utility.Escape`), cut at the realm. CHANGELOG entry under "Unreleased" (the heading becomes 1.3.0 at release).
- 2026-12-06 Claude: release block: `UI/ChallengeProbe.lua` (passive dev counters) must be removed before any release
  (feature 080 R4/R5).

- 2026-12-06 User: a multikill in progress needs a visible countdown ("active multikill in progress"), otherwise the
  player has no information; the name is "multikill", not "kill chain" (the run "Chain reaction" is now "Multikill
  rush"). Built: `Challenges.MultikillState`, tracker event `CHALLENGE_MULTIKILL`, banner display; validated as 083 V16.

- 2026-12-06 User: the guild chat announcement is optional and off by default (players turn it on in the options);
  banner and sound stay on by default.
- 2026-12-06 User: goal tasks keep counting past their target (up to the entry's maximum); the target reward stays
  instant, and after the week the top 3 of the members at the target get the best-of podium (60/40/25) on top.

## Open questions
- `SendChatMessage` to GUILD returned ok out of combat (probe); did the line show and no blocked dialog appear, and
  in combat? (needs: user confirmation, T12)
- Is `CHAIN_WINDOW` 1.0 s reachable: how far apart are the kills of one AoE pull seen through nameplates/UNIT_HEALTH?
  (needs: game, journal timestamps; T12)
- Does `UnitCreatureType`/`UnitCreatureFamily` return a secret in open-world combat on this client (the collection
  entry then lacks it and filters miss)? The saved collections hold type for 110 of 115 NPCs, so mostly not.
  (needs: game, T12)
