# Phoenix Feather battle item

Status: verifying (offline green, in-game checks open) | Since version: next GuildGames minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Phoenix Feather (90 AzeCoin) is a strong revive: in a companion duel a fainted team member gets up with 60% of its health and waits on the bench; outside a duel a fainted companion shown in the Abilities view gets up with 60%.

## How to use
- UI: Duel: Items > Phoenix Feather, then pick the fainted portrait. Outside: AZEcaught > Abilities > Items, click it on a fainted companion.
- Commands: none

## How it works
- Catalog entry `phoenixFeather` (kind battle, wound revive); `DuelMoves.RegisterItemEffect` with `target = "fainted"` and `share = DuelMoves.PHOENIX_FEATHER_SHARE` (0.60); the outside revive reads that share in `Items.EFFECTS.battle`. No stored shape change; the id travels as the `act` message `mv`.
- Messages: no change to any message shape.

## Localization
Name and effect line are `Text["..."]` in the catalog with German in `Locales/deDE.lua` (shop and items block); nothing of it is sent.

## Limits and known issues
- Ships in one release with the other battle items (both duel clients need the same version). Icon not yet checked in game.

## Changelog line
- Phoenix Feather: revives a fainted companion at 60%, in a duel or outside.
