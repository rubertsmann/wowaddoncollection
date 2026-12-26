# Client API findings (WoW Forever, build 71309, interface 16001)

Measured with `/shh probe` (feature 081), open world, a shaman around level 60. "Combat" = InCombatLockdown,
UnitAffectingCombat and PLAYER_REGEN_* all agree (they did in 197 of 198 combat samples).

## Readable in combat (an addon can decide on these)
| What | API | Notes |
|---|---|---|
| Own casts | `UNIT_SPELLCAST_SENT/START/SUCCEEDED/FAILED` (unit `player`) | spell id plain; 29 successful casts seen in combat |
| Spell on cooldown yes/no | `C_Spell.GetSpellCooldown(id).isActive`, `.isOnGCD`, `.isEnabled` | `startTime`, `duration`, `modRate` are secret |
| Spell usable / out of mana | `C_Spell.IsSpellUsable(id)` -> usable, noMana | |
| Action slot | `C_ActionBar.IsUsableAction`, `IsCurrentAction`, `GetActionCooldown(slot).isActive/isOnGCD/isEnabled` | times secret |
| Totem time left | `GetTotemTimeLeft(slot)` | `GetTotemInfo` is secret (presence, name, start, duration); slot = element |
| Target exists / attackable | `UnitExists`, `UnitCanAttack` | |
| Max mana | `UnitPowerMax("player", 0)` | |
| Duration objects | `C_Spell.GetSpellCooldownDuration` returns an object (for display widgets) | |

## Hidden in combat
| What | API | Behaviour |
|---|---|---|
| Buffs / debuffs by index | `C_UnitAuras.GetAuraDataByIndex` | raises "Auras cannot be accessed when secret while tainted by '<addon>'" |
| Buff by id / name | `GetPlayerAuraBySpellID`, `GetAuraDataBySpellName` | returns nil (looks like "no buff"), so nil in combat means unknown |
| Aura changes | `UNIT_AURA` payload | `isFullUpdate` and `addedAuras` secret |
| Cooldown times | see above | secret |
| Totem info | `GetTotemInfo` | secret |

## Hidden always (also out of combat)
- `UnitPower("player")` (current mana), `UnitHealth` of player and target, `UnitHealthPercent("target")`.

## Out of combat
Everything above is readable: auras with id, duration, expiration; cooldown times; totem info.

## Other
- `C_Secrets` exists (27 functions). In combat: `ShouldAurasBeSecret`, `ShouldCooldownsBeSecret`, `ShouldSpellAuraBeSecret`
  true; `ShouldTotemSlotBeSecret`, `ShouldActionCooldownBeSecret`, `ShouldUnitPowerBeSecret` false.
- `C_AssistedCombat` (Single-Button Assistant) exists but `IsAvailable()` is false for this shaman; no next spell.
- No `SPELL_ACTIVATION_OVERLAY_GLOW_*` event seen during the run.
- Cast id and buff id differ (Windfury Totem cast 10613, buff 10609); spellbook drag gives one rank (Lightning Shield
  10431 dropped, 945 cast). `GetCursorInfo` for a spell: `"spell", slot, "spell", spellId`.
- Spell names come in the client language (German here).

## Group, enemy buffs, enemy casts, hidden values (probe round 3, feature 085)
Measured in a dungeon group, 117 samples in combat, 106 out of combat (client 71309).

| What | API | Out of combat | In combat |
|---|---|---|---|
| Group member exists / dead | `UnitExists`, `UnitIsDeadOrGhost` (party1-4) | readable | readable |
| Group member in range | `UnitInRange` | **hidden** | **hidden** |
| Group member health, max, percent | `UnitHealth*` | **hidden** | **hidden** |
| Group member debuffs (id, `dispelName`) | `GetAuraDataByIndex(unit, i, "HARMFUL")` | readable (Magic seen) | raises (as for the player) |
| Dispellable by me | filter `HARMFUL|RAID` | readable (empty: a Magic debuff is not the shaman's) | raises |
| Enemy target buffs (id, `dispelName`, `isStealable`) | `GetAuraDataByIndex("target", i, "HELPFUL")` | readable | raises (a few samples at the pull still read) |
| Target is casting / channelling | `UnitCastingInfo` / `UnitChannelInfo("target")` | first value hidden while casting, **nil when not**: presence readable | channel seen hidden-but-present twice; no cast caught |
| Cast fields | casting 1-5, 7-9 hidden (name, times, castID, notInterruptible, spellId); 6 `false`; 10 a `CastBar-...` string. Channel 1-5, 7, 8 hidden; 6, 9 `false`; 10 `0` | | |
| Target cast events | `UNIT_SPELLCAST_*` for `target` | fire, spell id hidden | none fired in this run |
| Hidden value into a widget | `StatusBar:SetMinMaxValues/SetValue`, `FontString:SetText` with hidden health | works; `GetValue` returns it hidden | works |
| Spellbook | classic globals (`GetNumSpellTabs`, `GetSpellBookItemName`) | **absent** | |
| | `C_SpellBook` (`GetNumSpellBookSkillLines`, `GetSpellBookSkillLineInfo`, `GetSpellBookItemInfo`, `IsSpellBookItemLowRank`, ...) | present | |

Consequences: "target is casting" can be read from whether `UnitCastingInfo`/`UnitChannelInfo` return anything
(`issecretvalue` on the first value, never a comparison); whether it can be interrupted cannot. Group debuffs and enemy
buffs are for out of combat only. Group health can be shown (status bar) but not decided on.
Shaman spell ids seen (German client): Water Shield 408510, Riptide 408521 (runes), Purge 8012, Cure Poison 526,
Earth Shock 10412, Chain Heal 10622, Healing Wave 8005.

## Unit identity (probe round 4, feature 085)
Dungeon group, 19 samples in combat, 43 out of combat.

| What | API | Out of combat | In combat |
|---|---|---|---|
| Name / GUID of target, party1, mouseover | `UnitName`, `UnitGUID` | readable | **readable** |
| Unit comparison | `UnitIsUnit("target", "focus")` | readable | readable |
| Target of the player's cast | `UNIT_SPELLCAST_SENT` argument 2 | readable (empty for a self-cast) | **readable** |
| My buff on the target (Riptide) | `GetAuraDataBySpellName(unit, name, "HELPFUL|PLAYER")` | readable (`Springflut [Magic]`) | raises (auras) |
| Focus | | no focus existed in the run: `UnitExists("focus")` never true | |

Consequence: "my heal over time on my target" follows the cast event's target name in combat and the live read out of
combat (condition kinds `targetmybuff`, `focusmybuff`). Names are kept in memory only.

## Following a buff while hidden (probe round 5, feature 085)
Water Shield up before the pull, charges used up in the second fight.

| What | In combat | Out of combat |
|---|---|---|
| `GetAuraDataByAuraInstanceID("player", id)` | raises (139 of 140 samples) | readable |
| `GetUnitAuraInstanceIDs("player", "HELPFUL")` | raises | readable (6 ids) |
| `UNIT_AURA` `removedAuraInstanceIDs` / `updatedAuraInstanceIDs` | the list itself hidden | readable, names the removed buff |

Consequence: a buff ending early in combat (shield charges) cannot be seen. Fallback: `combatTrust` on the condition.
Button counts (probe round 6): `GetActionDisplayCount`, `GetActionCount`, `GetSpellDisplayCount`, `GetSpellCastCount`
are hidden in combat (72 of 72 samples) and empty or 0 out of combat, also for Water Shield with charges up: the
client shows no charge count for it, so they carry nothing to follow. `combatTrust` stays the way.
