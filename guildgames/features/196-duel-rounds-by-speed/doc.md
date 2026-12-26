# Duel rounds by speed

Status: verifying | Since version: 1.23.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every round of a companion duel both sides choose at the same time and in secret. Then the faster companion acts first. Each
move is quick, normal or slow, so a slow companion can still come first with a quick move. The duel level counts speed.

## How to use
- UI: the duel window. The speed is on each plate, quick / slow / always first is a small icon on the move button, a tick
  shows who has chosen, and the journal says who acts first and why.
- Commands: `/ggd testrounds` (dev build) starts a practice duel.

## How it works
- Order (`Duel.Order`): switch, battle item, moves with `first` (Block, guards, counters), then all others by companion speed x move
  speed (`DuelMoves.SPEEDS`: quick 150%, slow 70%). The same speed: a roll from the fight's seed.
- A companion that faints or is forced out before its turn loses it; an action that is no longer allowed is lost without a
  cooldown or a used item. Replacements are chosen after the round.
- Data (SavedVariables): no change.
- Messages: `pick` (a hash of the choice), then `act` (the choice and its nonce); docs/protocol.md, guild protocol 2.6.
- Modules: `Core/Minigames/Duel.lua` (rounds), `DuelSession.lua` (two open choices, one clock), `DuelRemote.lua` (hash and
  reveal), `Core/Base/Sha256.lua`, `DuelBot.lua`, `Core/View/DuelModel.lua`, `UI/DuelView.lua`, `Arena.DuelLevel`.

## Localization
All texts in English and German; only ids are sent, the reason for the order is built on each client.

## Limits and known issues
- Any lead in speed is worth the same: about 67% of the fights between otherwise equal companions.
- Both players need the same addon version, as before.

## Changelog line
- Companion duels run in rounds: both sides choose in secret, the faster companion acts first; the duel level counts speed.
