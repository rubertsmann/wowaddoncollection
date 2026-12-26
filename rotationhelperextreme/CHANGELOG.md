# Changelog

## Unreleased
- First version: Shows the next spell to cast from your own configurable, per-profile rule list.
- `/shh probe`: records which combat values this client lets an addon read; `/shh probe drop` reads spell ids by drag and drop.
- Rule editor (`/shh`, minimap left click): profiles (new, copy, rename, delete), rules added by dropping spells from the spellbook, toggled and moved, conditions per rule, live status dots.
- Next-spell window (`/shh show`) and live validation panel (`/shh check`, minimap right click) showing why each rule passes or fails and where each value comes from.
- Minimap button; `/shh minimap` hides it.
- Rules can require ALL or ANY of their conditions; conditions read as sentences with their live value ("when"/"unless").
- Spell catalogue (`/shh scan`, `/shh find`): scan spell ids, search by name or id, pick spells and target effects.
- Healer: profile template "Shaman healing" (editor profile menu) built from your spellbook: Earth Shock when the target casts, Water Shield, four totems, Cure Poison / Cure Disease and Purge (out of combat), Riptide, Chain Heal. New conditions: target casting, group effect type, target buff type. `/shh spells` lists your spells.
- Window: choose how many "up next" icons follow the big one (editor "Up next", `/shh next 0-8`); rules can share a priority level ("Same priority as the rule above"), shown with one border around their icons.
- Same-priority icons get an "or" mark between them. Buff conditions take "hidden: gone after N s": a buff that can end early in a fight (Water Shield charges) counts as gone after that time and is recommended again (shown as a guess).
- Probe: also records group members, enemy buffs, enemy casts and whether hidden values can be shown.
- Fight recording (`/shh fights`): recommendations and your casts, scored; validation panel can pause, copy a report and run a test mode with hidden buffs (`/shh test`).
