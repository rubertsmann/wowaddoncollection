# Endtrap (catch in dungeons)

Status: abandoned (shelved) | Spec: [spec](spec.md) | Verification: [verify](verify.md) | Data: [probe](evidence/probe.md)

## Outcome
The Endtrap (a Final Trap that also works in dungeons and raids) was built and tested in game, then shelved before any
release: inside an instance this client hides everything that identifies a creature, and every catch, companion and
guild record is keyed by NPC id and name.

## What the client shows in an instance (Ragefire Chasm, trash and the end boss)
- Secret: GUID (so no NPC id), name, sex, creature type, health, `C_TooltipInfo.GetUnit` (guid and text), the text of an
  own GameTooltip. The look (display id through a hidden model) was read once and missing on the second visit.
- Readable: level, classification, dead, tapped, attackable, CheckInteractDistance out of combat, threat in combat,
  power type, nameplate, instance name and id.
- Bosses: no `boss1` unit, `UnitIsBossMob` false; `ENCOUNTER_START` gives the encounter id and the localized boss name.

## What stays
- Dev: `/ggd caught dungeonprobe` (out of combat, in combat, on a boss) prints every read above as ok / secret / missing
  / error and writes it to the journal. It is the way to recheck after a client patch.
- Catching in dungeons and raids stays refused with "Catching does not work in dungeons and raids."

## If it comes back
A boss-only Endtrap is the one design the data allows: during a boss fight, catch the encounter's boss by its encounter
id and name, with the NPC id from a shipped table or the Encounter Journal (not yet probed). It cannot confirm the
target is that boss.
