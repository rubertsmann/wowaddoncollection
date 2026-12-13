# Companion box and party of six

Status: verifying | Since version: next minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
You carry a party of up to six companions. Every other catch waits, frozen, in the companion box, which opens from a
second tab on an innkeeper's dialog. There you change the party by dragging 3D portraits between a belt of six sockets
and a ring of boxed companions, and you can release companions for good. Duels use the whole party at once, and the
innkeeper's healing also fills every need of the party.

## How to use
- UI: talk to an innkeeper -> box tab (under the rest tab). Drag box -> socket (join or swap), socket -> socket
  (order), socket -> ring (store), anything -> centre gate (release, asks first). Right-click a portrait: Release,
  Rename, Details. The sort icon cycles newest / level / rarity / type. Escape, walking away, combat or a duel closes it.
- Collection > Caught lists every companion read-only: party rows gold, box rows with a box icon.
- Commands: none new. Dev `/ggd` commands still activate companions for tests.

## How it works
- Data (SavedVariables): unchanged shape. Party = `caught.activeIDs` (max 6), box = every other roster companion. New
  `db.ui.box.sort` (default "new") and `caught.boxHintShown` (one-time hint).
- Messages: no change. The auto team sends the existing duel `count` and `team` actions at the pick prompt.
- Modules: `Core/Minigames/AzeCaught.lua` (Party, Boxed, MoveToParty, MoveToBox, ReorderParty, Welcome, FillNeeds,
  BoxIntroduction), `Core/Minigames/Innkeeper.lua` (RestParty), `Core/View/Model.lua` (CompanionBoxLayout, drop
  targets, tooltip lines), `UI/CompanionBox.lua` (window), `UI/InnkeeperTab.lua` (box tab), `UI/DuelPick.lua` (auto
  team), `Core/Minigames/NpcDuels.lua` ("noparty").

## Localization
All new strings go through `Text` with deDE entries (sort names, refusals, tooltip lines, release confirm, hint).
Nothing new is stored or sent as display text.

## Limits and known issues
- No box capacity limit beyond the technical roster bound.
- The box opens only at an innkeeper; boxed companions cannot be healed or trained.
- Dev chat duels ("both sides", "loop") keep the manual team pick.

## Changelog line
- New: party of six and companion box at the innkeeper (drag and drop, release); duels use the whole party; the
  innkeeper fills every need.
