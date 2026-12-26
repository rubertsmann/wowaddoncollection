---
name: guildgames-new-challenge
description: Use when adding, changing, rewarding, retiring or rotating a GuildGames (AzeCaught) world event challenge (a weekly task or an active timed run), or when adding a new challenge metric (something new the tracker counts, like kills, NPC dialogs or distance on foot).
---

# Adding a GuildGames challenge

Every challenge is ONE entry in `guildgames/Core/Data/Challenges.lua`: `Challenges.WEEKLY` (weekly tasks, kind `goal`
or `best`) or `Challenges.ACTIVE` (timed runs, kind `run`). The panel, the banner, the sidebar, the payout and the
record section read the pools; nothing else lists challenges. `tests/test_challenges.lua` "pools are valid" checks every
entry, so a finished challenge is one whose tests pass.

## 1. Ask (one message, each with the default in brackets)
- Weekly task or active run? [weekly task]
- What counts: an existing metric (`kills`, `multikill`, `npcTalk`, `footDistance`) with which filter, or something
  new (then section 4 first)?
- Goal (a target paid at once on reaching it, then keeps counting for a podium among those at the target) or
  best-of (podium only, after the week)? [goal]
- Target and reward. Goal rewards are at most 60 AzeCoin (the test refuses more). Goal and best-of podiums are
  `BEST_REWARDS` (90/60/40), runs `RUN_REWARDS` (225/150/90); a different podium needs the user's yes.
- Spellbook: does the goal task pay a duel spellbook (`book = "common"|"rare"|"epic"`) [no]. About 2 of the 4 weekly
  tasks should carry one (today 6 of 13: 3 common, 2 rare, 1 epic). Legendary books come only from the book shop.

## 2. The entry
Append at the END of its pool. Never reorder, never delete, never reuse an id.

| Field | Rule |
|---|---|
| `id` | letters/digits/underscore, at most 16 characters, not `run`, unique across both pools. It is the key in saved data, in every member's record and in the payout marks: never rename it. |
| `metric` | one of `Challenges.METRICS` |
| `kind` | `goal` / `best` (weekly), `run` (active) |
| `target` | goal only: the instant reward is paid on reaching it, counting goes on past it |
| `maximum` | the highest value a record may carry (peer data above it is dropped); goals use the metric's limit (`KILLS_MAXIMUM`, `TALK_MAXIMUM`, `FOOT_MAXIMUM`), not the target |
| `reward` | goal only: the instant amount `N * COIN` at the target |
| `book` | goal only, optional: a spellbook of this rarity is paid with `reward` (same paid mark); `Challenges.BookFor(week, id)` picks the same book for every member (seed of week and id over `DuelAbilities.OfRarity`); the task row shows it, `tests/test_challenges.lua` "the same book for everyone" pins the rarities |
| `rewards` | every entry: three podium amounts after the week (goal: `BEST_REWARDS`, ranked among members at or past the target; payout mark `<id>+:<week>`) |
| `duration` | runs only, seconds (>= 60); the spec's runs are 300 |
| `filter` | kills only: `family` (a key of `Challenges.FAMILIES`), `types` (creature type ids, 1 beast, 6 undead, 7 humanoid ...), `classes` (`elite`, `rareelite`, `rare`, ...) |
| `stretch` | footDistance best-of only: the longest stretch instead of the total |
| `name`, `description` | `Text["..."]` literals (the locale test needs literal keys) |

Then, in the same change:
- `guildgames/Locales/deDE.lua`: a German line for the name and the description (enUS is the key itself).
  `tests/test_store_and_locale.lua` fails on a missing or unused key.
- A family filter: the family names are the client's LOCALIZED names in lower case; add both enUS and deDE to
  `Challenges.FAMILIES`. This client knows families only for tameable beasts (spiders, scorpids, wolves, ...), not for
  wasps, silithids or ravagers: a filter on those never matches. Check unknown ones in game first with a throwaway dev-only probe (section 4, step 6).

**Rotation:** `WeekSet` takes `WEEKLY_COUNT` tasks in series from the live pool, starting at
`weekIndex * WEEKLY_COUNT % #live`, and the active run `weekIndex % #live`. A week is frozen once a client has seen it,
but appending or retiring changes the set of every week NOT yet seen. So:
- give a new WEEKLY/ACTIVE entry a start `from` (a Monday 00:00 UTC): it joins the rotation only from that week, so
  earlier weeks keep their sets. Until the release Monday is chosen use `from = Challenges.UNSCHEDULED` (changes no
  week, so the entry can ship with unrelated releases); `/ggd ch add <id>` still tries it in the dev database;
- ship a pool change only in a release, never as a hotfix in the middle of a week; land it so it takes effect at a
  Monday (00:00 UTC);
- during the release week, members on the old and new version can see different sets for a new week. Records are
  keyed by challenge id, so nothing breaks: they rank against whoever has the same id.

**Retiring:** set `retired = true` on the entry (keep it; its id stays reserved). Retired entries leave the rotation;
old records for them are still read.

## 3. Checks
1. From `guildgames/`: `luajit tests/run.lua` → `N passed, 0 failed`. "pools are valid" guards the fields above.
   Then deploy (`python tools/pipeline/deploy.py guildgames` from the repo root) before any in-game check: the game
   runs a copy, so an undeployed change is not in it. Tell the user: `/reload`, or a game restart after a TOC change.
   "rotation takes 4 weekly in series and wraps" pins the shipped week sets ON PURPOSE: appending or retiring makes
   it fail for every week whose set moved (one more weekly entry already changes 2026-W53). Update its expected lists
   to the new sets and name the changed upcoming weeks in the CHANGELOG line, so the shift is a decision, not an
   accident.
2. For a new filter or rule: a test in `tests/test_challenges.lua` with a kill/sample that counts and one that does not
   (see "bug family filter in enUS and deDE, type and class filters").
3. Simulator: `powershell -File tools/wow-sim.ps1 -Addon guildgames -Mode shot -NoOpen -Delay 3000 -Lua <scenario>`
   (scenario like `guildgames/features/078-.../evidence/sim-panel-list.lua`): the name and the progress text must fit
   the 290 px row (name 190 px, reward 90 px).
4. Note it in `guildgames/CHANGELOG.md` under the coming version.

## 4. A new metric
The counting rules are pure (`Core/Data/Challenges.lua`); WoW is read only in `Core/Game/Api.lua`; the tracker
(`Core/Game/ChallengeTracker.lua`) connects them.
1. `Challenges.METRICS[name] = true`.
2. The rule in `nextValue` (and, if it needs state per event, in `scopeStep`). Every call goes through
   `Challenges.Note(myName, metric, amount, details, now, clock, grouped)`: the solo gate (grouped counts nothing),
   the week scope, the run scope and the completion events are already there. Do not count anywhere else.
3. The client read in `Api.lua`, secret-safe: `Api.NotSecret` / `rawget(_G, "issecretvalue")`, a plain `nil` means
   "no" on this client, a missing function must not error (see `flag()` there). A test in `tests/test_load.lua` with
   secret, nil and missing-function cases.
4. The event in `ChallengeTracker`: register it in `onEvent` (frame events) or `addon.Events.On` (addon events), call
   `handle(Challenges.Note(...))`. A test in `tests/test_challenge_tracker.lua` with the stubbed client.
5. The metric must not be farmable while grouped or by repeating one action (see `npcTalk`: each NPC counts once a
   week; `footDistance`: jumps over 15 yd per sample are dropped).
6. Unknown client behaviour (does the event fire in combat? is the value readable?) is measured first with a
   throwaway dev-only probe, never assumed (feature 078 `probe.md`, feature 080).
7. The section and the record format do not change for a new metric (values are numbers per id): no protocol bump.

## Rules
- A pool change is a gameplay change: CHANGELOG line, and the user's yes for rewards above the limits.
- Code comments carry no feature ids or dates (`tests/test_comments.lua`).
- Never edit files in the AddOns folder; deploy with `python tools/pipeline/deploy.py guildgames` (TOC change: restart).
