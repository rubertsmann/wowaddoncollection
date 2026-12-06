# World event challenges (weekly tasks and active challenge)

Status: verifying | Since version: 1.3.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Each week (Monday 00:00 UTC) every member gets the same 4 tasks out in the open world and one timed "active" run.
Tasks count kills of enemies that fought you (with creature filters), distinct NPCs you talk to and yards walked on
foot, only while you play solo. Goal tasks pay once when they reach their target and keep counting; after the week the top 3
of everyone at the target, the best-of tasks and the run are ranked across the guild and the week's top 3 get AzeCoin. Completions are announced: your own with a banner (and in guild chat if you turn that on), other members' as a banner.

## How to use
- UI: `/gg` (dev: `/ggd`) > the seventh icon, Challenges. The panel lists the week's tasks (progress bar, reward,
  check when done) and the time left in the week. Click a task for every member's progress. The card at the bottom
  holds the active run: **Start** (solo, once a week) runs "3, 2, 1, Go!" and then 5 minutes; a HUD shows the time and
  the score, also with the window closed. Click the card for the run ranking; the sidebar shows it too.
- Options: Options > AddOns > GuildGames AZEcaught > Challenges: guild chat line (default off, opt-in), banner and sound (default on).
- The AzeCoin balance and the wallet are now in the bar at the bottom of the window.

## How it works
- Pools and rules (pure): `Core/Data/Challenges.lua`. `WEEKLY` (12 entries) and `ACTIVE` (4 runs), append-only;
  `WeekSet(weekKey)` takes 4 weekly entries in series from `START_WEEK` 2026-W50 and one active entry. Metrics: `kills`
  (with family/type/class filters), `multikill` (kills seen within `CHAIN_WINDOW` 1.0 s), `npcTalk` (distinct NPC ids),
  `footDistance` (0.5 s position samples, jumps over 15 yd dropped, the first sample after loading dropped; best-of uses
  the longest stretch, ended by 3 s still). Everything goes through `Challenges.Note`, which refuses grouped events.
- Client side: `Core/Game/ChallengeTracker.lua` (kills from `Catcher.CheckKill` via `ENEMY_KILLED`, dialog events,
  the 0.5 s sampler, countdown, run end on a group join, record writes, payout and peer check every 60 s, my chat line
  queue). WoW reads in `Core/Game/Api.lua` (`IsGrouped`, `PlayerPosition`, `MovementState`, `NpcID`, `InCombat`,
  `SendGuildChat`), secret-safe.
- UI: `UI/ChallengesView.lua` (panel, overlay), `UI/ChallengeBanner.lua` (banner queue: one per 5 s, 10 waiting, the
  rest as "+N more"; countdown; HUD), `UI/GamesTab.lua` (icon, sidebar ranking), `UI/Window.lua` (bottom bar,
  `UI.Layout`), `UI/AzeCaughtOptions.lua` (toggles); texts in `Core/View/Model.lua`.
- Data (SavedVariables, per character): `caught.challenges = { weeks = { [weekKey] = { tasks, active, progress, done,
  talked, talkedCount, run? } }, paid = { ["<id>:<weekKey>"] = day } }`, 3 weeks kept, sanitized on load. Account-wide
  `db.ui.challenges = { chat, banner, sound }`.
- Messages: no new message type. The game record gets an optional `challenges` section (protocol 2.2):
  `{ [weekKey] = { [taskID] = value, run = { id, s, f } } }`, see `docs/protocol.md`. Written at most every 30 s while
  progress changes, at once on a completion or run start/end. 2.1 members drop it.
- Payout: goal rewards at once (ledger kind `challenge`); goal podiums (members at the target, paid mark `<id>+:<week>`),
  best-of and run podiums after the week ended plus
  `Boards.PAY_DELAY`, once per client, from the records it holds.

## Localization
All names, descriptions, banners, the HUD and the chat line are `Text[...]` with deDE translations. The guild chat
line goes out in the sender's language. Creature family filters hold enUS and deDE names (the client returns
localized family names). Only ids and numbers are stored or sent.

## Limits and known issues
- Kills count only when the death is seen on a nameplate/target/mouseover unit (no combat log on this client); in
  instances most kills do not count. Foot distance counts outdoors only.
- The family filter works only for tameable beast families (the client has no family for wasps, silithids, ravagers).
- Other members' completions arrive with their synced record (up to about a minute late).
- The client is trusted (no anti-cheat), like the guild boards.
- Watched on live (no probe data, feature 080): the kill gaps of an AoE pull (`CHAIN_WINDOW` 1.0 s), grouped play and
  the guild chat line in combat.

## Verification
See [verify.md](verify.md): rules, tracker and UI logic offline (`luajit tests/run.lua`), layout and panel in the
simulator; the in-game checklist there is still open.
