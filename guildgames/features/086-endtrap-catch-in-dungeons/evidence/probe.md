# Dungeon probe results

Source: dev SavedVariables journal (`caught.dungeon.probe`), 2026-12-08 23:11, a 5-player dungeon ("party").

## Un-pulled elite, out of combat
| Read | Status | Value |
|---|---|---|
| exists | ok | true |
| guid | **secret** | (so no NPC id) |
| name | **secret** | |
| classification | ok | elite |
| level | ok | 14 |
| health / healthMax | secret | |
| creatureType | secret | |
| canAttack | ok | true |
| dead | ok | false |
| tapDenied | ok | false |
| faction | missing | |
| interact3 / interact4 | ok | false / true |
| display (hidden model) | ok | 11266 |
| nameplate, threat | missing | |

Same visit: 3 Endtrap uses refused with `reason=hidden` (no NPC id), as the code says for a secret GUID.

## Not yet probed
In combat, boss.

## Second visit, extended probe (2026-12-08 23:20-23:21, Ragefire Chasm, instance id 389)
Three probes 5 s apart: un-pulled, in combat, dead. All level 14 elite; `boss1` false, `UnitIsBossMob` false and no
ENCOUNTER_START, so none of the three was a boss (or the client shows no boss as one here).

| Read | Un-pulled | In combat | Dead |
|---|---|---|---|
| guid, name, sex, creatureType, health | secret | secret | secret |
| C_TooltipInfo guid / line 1 / line 2 | secret | secret | secret |
| own tooltip lines 1-3 | secret | secret | secret |
| display, modelFile (hidden model) | missing | missing | missing |
| level / classification | 14 / elite | 14 / elite | 14 / elite |
| dead / tapDenied / canAttack | false / false / true | false / false / true | true / false / true |
| interact3 / interact4 | false / true | skipped | true / true |
| threat | missing | 3 | missing |
| powerType | 1 | 1 | 1 |
| nameplate | yes | yes | missing |
| instanceName / instanceID | ok / 389 | ok / 389 | ok / 389 |
| family, raidIcon, boss1Name, boss1Npc, encounter | missing | missing | missing |

The display id read in the first visit (11266) was not readable this time: the look is not a reliable key either.

## Boss (2026-12-08 23:24, Ragefire Chasm, last boss)
Three probes: just before the pull, in the fight, dead. Level 16 elite. Unit reads as for trash (GUID, name, tooltips
secret; boss1 false; UnitIsBossMob false; look missing). New: ENCOUNTER_START is readable:
`encounter = 2733 "Taragaman der Hungerleider"` (id and localized boss name, from the second probe on; it is never
cleared, so the dead probe still shows it).
