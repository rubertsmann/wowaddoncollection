# 078 Challenges: in-game probe (Phase 0, before the build)

Throwaway dev-only commands (`/ggd ch ...`, file `UI/ChallengeProbe.lua`, dev build only) that record the real client
data the design depends on. Every probe line is printed in chat **and** saved in `GuildGamesDevDB.challengeProbe`
(at most 3000 lines), so after a `/reload` or logout Claude reads the results from
`WTF\Account\<account>\SavedVariables\GuildGamesDevDB.lua`, with no screenshots needed. The file and its TOC line are
removed again before the build starts (plan.md Task 1 is blocked until then).

## What it answers
| Probe | Question (spec Open questions / Decisions) | Decides |
|---|---|---|
| Q1 | Is `UnitPosition("player")` readable outdoors? In a city, in an instance? A secret? | footDistance kept or replaced (fallback zones visited) |
| Q2 | How many yards per 0.5 s on foot, walking, in travel form, mounted, on a flight path? | `FOOT_JUMP_CAP` (15) |
| Q3 | A teleport without a loading screen gave one sample of **71.1 yd** in 0.5 s on the same instance; the 15 yd cap drops it. Loading screens not sampled. | `1765.43 walk dt=0.50 step=71.10 ...` | cap 15 confirmed; first sample after a loading screen still dropped (by design, not observed) |
| Q4 | Do `IsMounted`, `UnitOnTaxi`, `UnitInVehicle`, `IsFlying`, `IsSwimming`, `UnitIsDeadOrGhost`, `GetShapeshiftFormID` read right? | `Api.MovementState` |
| Q5 | Do `IsInGroup(LE_PARTY_CATEGORY_HOME/INSTANCE)` and the `LE_` constants exist; which events fire on invite/leave? | solo gate, run stop |
| Q6 | Which of GOSSIP_SHOW, QUEST_GREETING, QUEST_DETAIL, MERCHANT_SHOW, TRAINER_SHOW fire, and is `UnitGUID("npc")` readable? | npcTalk tracker |
| Q7 | No live kill lines. From the saved AZEcaught collections (live 115 NPCs, 84 killed; dev 106, 68 killed): creature type stored for 110/115; family stored **localized** (deDE `Skorpid`, `Hyäne`, `Katze`, `Windnatter`, `Schildkröte`; enUS from an older session) and only for tameable families (basilisk, hippogryph, gryphon, rock worm: none, matching this client's pet families). Classes seen: `normal`, `elite`; no `rare` yet. Kill gaps not measured. | SavedVariables `GuildGames.lua` / `GuildGames-Dev.lua` collection `st.type` / `st.family` / `cls` | type filters fine; bugs = Spider/Skorpid families only; chain window stays 1.0 s unverified |
| Q8 | Does `SendChatMessage(text, "GUILD")` from an addon work out of combat and in combat, without a blocked-action dialog? | announcements |
| Q9 | `GetServerTime()` and the week key the client computes | rotation |

## Commands
| Command | Does |
|---|---|
| `/ggd ch` | lists the commands |
| `/ggd ch env` | one snapshot: Q1, Q4, Q5, Q9 values, each marked `secret` / `nil` / missing |
| `/ggd ch walk [seconds]` | samples position + movement every 0.5 s (default 60 s, max 600); one line per sample, a summary at the end; again: stop |
| `/ggd ch watch` | on/off: records NPC dialog events, AZEcaught kills (with gap, type, family, class), group, loading screen and combat events |
| `/ggd ch chat` | sends ONE line to guild chat: `[GuildGames dev] chat test, please ignore` and records the result. Your guild sees it. |
| `/ggd ch show [n]` | prints the last n probe lines (default 15) |
| `/ggd ch clear` | empties the probe log |

## Steps (you, in game; about 20 minutes)
Before: Claude deploys the dev build (`python tools/pipeline/deploy.py guildgames`). A new file needs a **game restart**,
not only `/reload`. Then `/console scriptErrors 1`.

1. **Start.** Log in on a character in the open world, solo. `/ggd ch clear`, then `/ggd ch env`. Expected: a line
   `env position x=... y=... instance=...`. Watch for `secret` or `nil` there (that is Q1).
2. **Recorder on.** `/ggd ch watch` (prints `watch on`). Leave it on for steps 3-8.
3. **Walking.** `/ggd ch walk 90`, then: stand still ~5 s, walk (`/walk` or numpad `/`) ~10 s, run ~20 s, jump a few
   times, swim ~10 s if water is near, run again ~10 s, then mount and ride ~20 s. Wait for the `walk done` summary.
4. **Shape forms (if a druid or shaman is at hand).** `/ggd ch walk 40`: travel form / Ghost Wolf ~15 s, cat form ~15 s.
5. **Teleports.** `/ggd ch walk 120`, then any of: use a portal or a mage portal, hearthstone, take a flight path
   for ~30 s (you can leave the taxi only when it lands; the walk ends by itself). Each loading screen gets its own line.
6. **NPC dialogs.** Open (and close) each, a few seconds apart: a gossip NPC (innkeeper, guard), a quest giver with one
   quest (quest detail) and one with several quests (greeting), a vendor, a class or profession trainer. Talk to the
   same vendor twice.
7. **Kills.** Kill 3-4 single enemies (one beast, one spider/wasp/scorpid if near, one humanoid). Then pull 3+ enemies
   at once and kill them with AoE so they die close together. If an elite or rare is near, kill it too. One enemy that
   another player tagged first (grey name) counts as a bonus line.
8. **Group.** Ask a guild member to invite you: accept, wait 5 s, leave the group. (Or invite and they decline: the
   lines show which events fire.) A follower dungeon queue, if available, answers the instance category.
9. **Guild chat.** Out of combat: `/ggd ch chat` (your guild sees one test line). If you dare: start a fight and run
   `/ggd ch chat` in combat; a "blocked" dialog or an error line is the answer.
10. **Save.** `/ggd ch watch` (off), then `/reload` (this writes the SavedVariables file). Tell Claude "probe done".
    If you are on a deDE client, say so (the family names in step 7 are then German, which is what Q7 needs).

## After (Claude)
- Read `GuildGamesDevDB.lua` (`challengeProbe.lines`), fill the results table below, update spec.md Decisions and
  Open questions (jump cap, chain window, footDistance kept or replaced, deDE family names, guild chat).
- Remove `UI/ChallengeProbe.lua` and its TOC line; suite green; log entry; then plan.md Task 1.

## Results
| Probe | Result | Evidence (probe line) | Decision |
|---|---|---|---|
| Q1 | **Readable** outdoors (Feralas), also in combat; `UnitPosition` gives y/x/z/instance (instance 1 = Kalimdor), `C_Map.GetPlayerMapPosition` works too. City / instance not tried. | `1405.95 env position -2765/2623.40/0/1`; `1431.83 ... combat=true` with a position | footDistance **kept** |
| Q2 | Running: 3.3-3.6 yd per 0.5 s (max 3.63, = 7 yd/s). Ghost Wolf (`form=16`) speed 9.8 yd/s = 4.9 per sample. Mount / walk mode / swim / taxi not sampled. `GetUnitSpeed` is **secret in combat**. | walk summaries `maxFootStep=3.63`; `1411.51 env ... form=16 speed=0/9.80/7/4.72` | cap 15 stays (4x running); mounts are excluded by `IsMounted`, not by the cap |
| Q3 | **No data**: no portal, hearthstone, flight path or loading screen during a walk. | none | open |
| Q4 | All flags readable (false) when on foot; no positive case (mounted, taxi, swim, flying, dead) recorded. | env lines | open for the positive cases |
| Q5 | `LE_PARTY_CATEGORY_HOME = 1`, `LE_PARTY_CATEGORY_INSTANCE = 2`, `IsInGroup(1/2)` readable (false). No group join/leave recorded. | `env LE_HOME=1 LE_INSTANCE=2 ...` | constants confirmed; events open |
| Q6 | `GOSSIP_SHOW` and `MERCHANT_SHOW` fire, `UnitGUID("npc")` readable (`Creature-...`), NPC id correct. An innkeeper fires GOSSIP then MERCHANT for one visit, and GOSSIP again on a revisit: distinct ids are needed. QUEST_GREETING / QUEST_DETAIL / TRAINER_SHOW not tried. | `1584.49 talk GOSSIP_SHOW ... npc=7737`, `1586.61 talk MERCHANT_SHOW ... npc=7737` | npcTalk works as designed |
| Q7 | **No data**: no kill while `watch` was on (the fight at 1431 was before `watch on`). | none | open (chain window, secret type/family, deDE family names) |
| Q8 | `SendChatMessage(..., "GUILD")` out of combat: `ok=true`, no Lua error. Whether the line showed in guild chat and no dialog appeared: user to confirm. In combat: not tried. | `1611.12 chat sent combat=false ok=true error=nil` | likely fine; combat open |
| Q9 | Server time 1796549628 = Sun 2026-12-06, week `2026-W49`, as computed offline. Client locale **deDE**. | `env serverTime=1796549628 week=2026-W49`, `locale=deDE` | rotation OK; deDE names matter for filters |

## Accepted gaps
- 2026-12-06 user: "i think that should be enough data". Not measured: kill gaps for `CHAIN_WINDOW`, live creature
  type/family in combat (secret or not), positive movement states (mounted, taxi, swim, flying, dead), loading screens,
  group events, QUEST_GREETING / QUEST_DETAIL / TRAINER_SHOW, guild chat in combat. They stay as in-game checks in
  spec T12 / verify.md.

## Passive counters (run 3, while playing normally)
`UI/ChallengeProbe.lua` again, now passive: it starts at login in the dev build, needs no command, and keeps
`GuildGamesDevDB.challengeProbe` = `counters` (aggregates), `steps` (per movement state: samples, moving samples,
yards, largest step), `kills` (800 newest: gap, stored and live type/family/class, combat, tap, grouped), `jumps`
(300 newest: steps over 15 yd, instance changes, first sample after a loading screen), `events` (600 newest: dialogs,
group changes, loading, death/alive, control lost/gained), `sessions`. Covers the accepted gaps except guild chat in
combat, which stays manual: `/ggd pc chat` (posts one guild line). `/ggd pc` prints the counters, `/ggd pc reset`
empties them. The user reports when the play session ended; then Claude reads the file and fills the table below.

| Gap | Counter / ring | Result |
|---|---|---|
| Kill gaps (CHAIN_WINDOW) | `killGap.*`, `kills` | |
| Creature type/family in combat | `combatTarget.*`, `killLive.*`, `killStored.*` | |
| Mounted / taxi / swimming / flying / dead / forms | `steps.<state>` | |
| Loading screens, jumps | `jumps`, `event.LOADING_SCREEN_*` | |
| Group invites | `events` GROUP_*, `event.GROUP_*` | |
| Quest giver / trainer | `dialog.*` | |
| Guild chat in combat | `chat.*` (manual) | |
