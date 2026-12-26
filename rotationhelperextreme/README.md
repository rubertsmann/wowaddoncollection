# Rotation Helper Extreme

Shows the next spell to cast from your own configurable, per-profile rule list.

## Use
Build a priority list of rules: the first rule whose checks all pass is the spell to press (big icon), the next passing
ones show small beside it. The addon cannot cast for you in combat; press the shown spell's own key.

| Command | Effect |
|---|---|
| `/shh` | rule editor (also: minimap button, left click) |
| `/shh show` / `hide` / `lock` / `unlock` | the next-spell window |
| `/shh check` | validation panel: every rule and check live, value sources, recommendations vs. your casts (minimap right click) |
| `/shh fights` | recorded fights: how often you cast the recommended spell |
| `/shh test` | test mode: treat buffs and debuffs as hidden outside combat too (as the client does in combat) |
| `/shh scan [from] [to]` / `find` | spell catalogue: scan spell ids (default 1-500000), search by name or id |
| `/shh profile [name]` | list or switch profiles (editor profile menu: also "New from template: Shaman healing") |
| `/shh next [0-8]` | how many small "up next" icons follow the big one |
| `/shh minimap` | show or hide the minimap button |
| `/shh spells` | the spells you know, highest rank, with their ids |
| `/shh probe [s]` / `report` / `drop` | client probe: what this client lets an addon read |

Rules: a spell (dropped from the spellbook or picked from the catalogue), on/off, "only when off cooldown and usable",
and conditions that must ALL hold or of which ANY is enough. Conditions: spell ready, spell usable, buff on me,
effect on target, totem, in combat, attackable target, target casting, group effect type, target buff type, my buff on
my target / focus; each "when" or "unless", with an optional seconds threshold. A rule can share the priority of the
rule above: the window draws one border with "or" marks around such icons.

Buffs and debuffs are hidden from addons in combat: they then come from the last read before combat and from your own
casts (duration learned outside combat). Effects other players put on your target are not seen in combat. A buff that
ends early in a fight (shield charges) cannot be seen going: give its condition "hidden: gone after N s". What the
client lets an addon read is measured with `/shh probe` and listed in `docs/api-findings.md`.

## Development
- Tests: `luajit tests/run.lua` (in this folder).
- Into the game: `python tools/pipeline/deploy.py rotationhelperextreme` (from the repo root; `--watch` keeps copying) installs
  the dev build as `AddOns\RotationHelperExtreme-Dev` (`/shhd`, `RotationHelperExtremeDevDB`), next to the live `RotationHelperExtreme`. Restart the game
  after a TOC change; Lua edits need a re-deploy and `/reload`.
- Release zip: `python tools/pipeline/build.py rotationhelperextreme` -> `dist/RotationHelperExtreme-<version>.zip` (reproducible; what ships is
  `ship` in `tools/pipeline.json`). Releases follow `.claude/skills/release/SKILL.md`.
