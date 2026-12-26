# Healer profile: group, purge and interrupt

Status: verifying | Since version: 0.1.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A ready-made "Shaman healing" profile built from the spells your character knows, plus the conditions a healer needs:
interrupt when the target casts, cleanse and purge by effect type (out of combat), your heal over time on the member
you have selected, and a time limit for buffs that end early in a fight. The window can show more "up next" icons and
marks rules of equal priority with a border and "or".

## How to use
- Editor profile menu: "New from template: Shaman healing..." (the chat names spells your spellbook lacks).
- Conditions: "Target casting", "Group effect type" (Poison, Disease, Magic, Curse), "Target buff type", "My buff on
  my target", "My buff on my focus"; buff conditions have "hidden: gone after N s" (0 = full duration).
- Rule detail: "Same priority as the rule above". Header: "Up next: N".
- Commands: `/shh spells` (known spells, highest rank, ids), `/shh next [0-8]`, `/shh probe ...` (diagnostics).

## How it works
- Template: `Core/Data/Templates.lua` `Templates.LIST`; a role table of rank-1 ids, resolved by name against the
  spellbook (`Api.SpellbookSpells`, `C_SpellBook`) or `IsSpellKnown` for runes. Rules, in priority: Earth Shock
  (target casting), Water Shield (missing), four totems (fire, earth, water, air: missing or under 5 s), Cure Poison,
  Cure Disease (group effect, out of combat), Purge (target Magic buff, out of combat), Riptide (in combat, no
  attackable target, unless my Riptide is on my target), Chain Heal (in combat).
- Target casting: `UnitCastingInfo` / `UnitChannelInfo` answer nothing when the target does not cast; a hidden answer
  still means "casting". Whether it can be interrupted is hidden.
- My buff on a unit: out of combat a live read (`HELPFUL|PLAYER`); in combat the name `UNIT_SPELLCAST_SENT` gives for
  the cast's target, compared with the unit's name. Names live in memory only; durations are learned per spell.
- Hidden-buff limit: `combatTrust` caps a timer or pre-combat state, counting from the cast or the pull; the check's
  source is then `guess`.
- What the client allows is measured by the probe and written in `docs/api-findings.md` (rounds 3-6).

## Limits and known issues
- In combat: group debuffs, enemy buffs, any buff's removal and charge counts are hidden; group health and range are
  hidden always. Cleanse and purge rules wait in combat.
- Riptide on several members: each is followed by name; a cast whose target name is hidden is not followed.
- `focusmybuff` is untested (no focus in any probe run).
- Riptide's duration falls back to 15 s until it is read out of combat.

## Localization
Spell names from the client (works in the German client); dispel types are the client's English tokens.

## Verification
See [verify.md](verify.md). In game: probe rounds 3-6, the template; open: Earth Shock, Riptide and the Water Shield
limit in fights, focus.
