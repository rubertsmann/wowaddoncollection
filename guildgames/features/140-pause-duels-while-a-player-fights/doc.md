# Pause duels while a player fights

Status: verifying | Since version: unreleased (1.14.0 planned) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A companion duel no longer ends when a player gets into a fight. While either player is in combat the duel pauses:
every timer stands, a Paused box says who is in combat, and the duel goes on, with the seconds each timer had left,
when both are out of combat. If the pauses add up to 5 minutes, the duel ends without a winner.

## How to use
- UI: Options > AddOns > GuildGames AZEcaught > Companion duels: "In combat: pause duel" (default) or "In combat: end
  duel". The inviter's choice counts for both players; the invite prompt shows a pause icon when it pauses. Against
  NPCs, bots and dungeon bosses your own choice counts.
- In the duel: the Paused box sits over the scene between the two plates; hover it for the time the pause may still
  last. Giving up still works while paused.
- Dev: `/ggd duel probe on|off` journals whether the client sends guild addon messages in combat.

## How it works
- Data (SavedVariables): `db.ui.duels.combat` = `"pause"|"end"` (missing = pause). Nothing else is stored.
- Messages: protocol 2.5, additive: `inv.pz` = 1, `DUEL k = "pz"|"rs"` with `o` 0/1 (does the sender hold the receiver
  paused). See docs/protocol.md "Companion duels".
- Modules: `Core/Minigames/DuelSession.lua` (Pause, Resume, PausedFor, PAUSE_LIMIT, frozen timers),
  `Core/Minigames/DuelRemote.lua` (pz/rs, SendState, 10 s repeat), `Core/Game/Duels.lua` (OnCombat on
  PLAYER_REGEN_DISABLED/ENABLED), `UI/DuelView.lua` (paused box, PauseLines), `UI/DuelPrompt.lua` (pause icon),
  `UI/AzeCaughtOptions.lua` (toggle).

## Localization
12 new strings, English keys with German translations in `Locales/deDE.lua`. Nothing localized is sent: the wire
carries only `pz`, `rs`, `o`.

## Limits and known issues
- If the client refuses a guild message in combat (seen in a dungeon), the opponent learns of the pause up to 10 s
  late; a turn of mine with less than about 5 s left could then run out on the opponent's side. The probe (T1) tells
  how often this happens.
- The roster's offline check still voids a paused duel.
- The option sits in a third row of the duel options; on a small options page it may wait for the scroll of 141.
- An invite still ends on combat (invites in combat were already declined as busy).

## Changelog line
- Companion duels pause while a player is in combat instead of ending (option: pause or end; 5 minutes paused end it).
