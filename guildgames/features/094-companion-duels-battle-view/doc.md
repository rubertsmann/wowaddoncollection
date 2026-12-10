# Companion duels: battle view

Status: done | Since version: 1.5.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
When both duel teams are in, the fight opens in its own movable window: the opponent's companion top right facing
you, yours bottom left from behind, each with a plate (name, arena level, health, team dots, an icon row for block
and stages). On your turn you attack with one of four moves, switch, or give up; every move plays with poses,
particles and floating numbers, and the opponent's turn plays the same way. The end shows Victory, Defeat, Draw or
Duel cancelled for 5 s, then the window closes.

## How to use
- Starts by itself after the team pick (invite at a guild member's name, 092/093).
- Ring (left of the menu): seconds left for the side that acts; red with a tick in your last 10 s. Hover: whose turn.
- Menu icons (names in tooltips): Fight (four move cards and Back; a greyed card has a red badge, its tooltip says
  why), Items (greyed until 095), Switch (your team with health; fainted and active ones greyed), Give up (asks first).
- After a faint of yours the switch list opens by itself (no Back).
- Close button or Escape mid-duel: the "give up?" confirm, never a forfeit by accident.
- Options > AddOns > GuildGames AZEcaught > Companion duels: "Battle effects: full / reduced" (reduced: poses,
  numbers and icons, no particles).
- Dev build: `/ggd duel bot | both | watch` (both: you act for the side whose turn it is, side A stays at the bottom,
  an A/B badge on the ring; watch: bot against bot, no input).

## How it works
- Data (SavedVariables): none for the fight; the option is `db.ui.caught.duelEffects` ("reduced" or absent).
- Messages: no change (the view reads the session; 091 carries the actions).
- Modules:
  - `Core/View/DuelModel.lua` (pure, in `addon.Model`): plate rows, turn row, refusal texts, journal lines, end row,
    effect plans per event kind (`DuelEffectPlan`, timed steps from the move's element, rarity and the event), plan
    contexts, the particle-step filter.
  - `UI/DuelView.lua`: `DuelView.Layout(options)` (every rectangle of every state), the frame, the two actor views
    (`ModelView` preset `actor`, area `duel`), plates, ring, menu, cards, slots, dialogs, the playback queue
    (`Enqueue`, `Update`, `RunStep`) with an 80-particle budget, the intro and the end.
  - Model view normalization (T0): `ModelView.PRESET.actor`, `ModelView.FACING`, `ModelView.TypeIcon` (portrait
    fallback), `PetView.Portrait`; every view names a journal area.

## Localization
All texts via `Text[...]` with deDE; names (nicknames, species, players) are escaped in DuelModel. Nothing is sent.

## Limits and known issues
- Items is greyed until 095; statuses, cooldowns and elements of the 096 catalog have plans and icon slots but the
  engine does not produce them yet.
- The plates show icons for block and stages; status icons fall back to a question mark until 096 names them.
- RF1 (a model that never renders), RF3 (UI scale) and RF5 (/reload) are reasoned, not yet seen in game.
- In-game look, sounds, frame rate and the new icon paths: verify.md V1-V10.

## Verification
See [verify.md](verify.md): offline 470 passed, 0 failed; in game confirmed by the QA run (2026-12-10); a real two-member duel is still open.
