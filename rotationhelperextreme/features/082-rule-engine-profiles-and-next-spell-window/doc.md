# Rule engine, profiles and next-spell window

Status: verifying | Since version: 0.1.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Shows the spell to press next from your own priority list of rules: a big icon for now, small icons for what comes
after. Each rule is a spell plus conditions; the first rule whose checks hold wins. A validation panel shows every
check live with the source of its value, and every fight is recorded and scored.

## How to use
- UI: minimap button (left: editor, right: validation panel). Editor: drop spells from the spellbook on the blue box
  (or "Find..."), order with ^ v, click a rule to edit its conditions ("when" / "unless", ALL or ANY), header buttons
  for the profile, "Up next" count, the window and the catalogue.
- Commands: `/shh` editor, `/shh show|hide|lock|unlock`, `/shh check`, `/shh fights`, `/shh profile [name]`,
  `/shh next [0-8]`, `/shh scan [from] [to]`, `/shh find`, `/shh test`, `/shh minimap`. Dev copy: `/shhd`.

## How it works
- Data (`RotationHelperExtremeDB`, schema 2): `profiles[name].rules[i] = { spell, enabled, checkReady, match,
  samePriority?, conditions = { { kind, enabled, negate, seconds, spell?, slot?, dispel?, combatTrust? } } }`,
  `characters[key].profile`, `display` (position, shown, locked, nextCount), `fights` (last 5), `learned.durations`
  (`buff:<spell>`, `debuff:<spell>`, `hot:<spell>`; no unit names).
- Engine (pure): `Core/Engine/Rules.lua` evaluates each rule to pass / fail / unknown; a hidden value is unknown, never
  false. `Core/Engine/Tracker.lua` follows auras when hidden: live read, the read before combat, own casts plus learned
  duration. `Core/Game/State.lua` gathers the facts (WoW calls only via `Core/Game/Api.lua`). 10 evaluations a second
  while a panel is open or a fight runs.
- Messages: none.

## Limits and known issues
- Buffs and debuffs are hidden in combat; effects others put on the target are not seen then. A buff that ends early
  (shield charges) is not seen going: use "hidden: gone after N s" (feature 085).
- The addon cannot cast or bind keys in combat; the player presses the shown spell.
- The catalogue scan is kept for the session only.

## Localization
Spell names come from the client in its language; rules store spell ids. UI text is English.

## Verification
See [verify.md](verify.md): in game R1, R2, R4-R6, R12; offline the rest; R8 (panel in a fight) open.
