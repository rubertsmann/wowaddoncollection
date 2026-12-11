# API findings (GuildGames, WoW Forever, interface 16001)

Facts about this client that code relies on. Each entry names how it was found.

## NPC dialogs (gossip): recognising an innkeeper

Found with `/ggd innprobe` on a German client (deDE), 2026-12-11, at an Undercity innkeeper (npc id 6741).

| Question | Answer |
|---|---|
| Modern gossip API | `C_GossipInfo` exists; `GetOptions()` returns a list of `{ name, icon, gossipOptionID, orderIndex, flags, status, rewards, selectOptionWhenOnlyOption }` |
| Legacy `GetGossipOptions()` | absent |
| The hearthstone option | `icon = 132052` (`Interface\GossipFrame\BinderGossipIcon`), `gossipOptionID = 96513`, localized `name` ("Ich möchte dieses Gasthaus zu meinem Heimatort machen.") |
| Other options of the same NPC | dungeon info: icon 132053 (gossip), id 96511; vendor: icon 132060 (vendor), id 142299 |
| Tooltip (`C_TooltipInfo.GetUnit("npc")`) | line 2 is the NPC's title, localized ("Gastwirt"), so not usable without a string per language |
| `IsResting()` | true at the innkeeper (also true in any city, so it is no signal of its own) |
| `GetBindLocation()` | the home inn's zone name ("Kargath"), unrelated to the NPC in front of you |
| Dialog frame | `GossipFrame` is the Mainline frame, 338x495: `GreetingPanel` holds `ScrollBox`, `ScrollBar` and `GoodbyeButton` (options are ScrollBox elements, not fixed buttons) |

Second innkeeper (Orgrimmar, npc id 9356, 2026-12-11 10:48), probed after hearthing home:

| Option | Icon | Option id |
|---|---|---|
| dungeon info | 132053 | 96311 |
| vendor ("Ich sehe mich nur mal um.") | 132060 | 96313 |
| hearthstone ("…zu meinem Heimatort machen.") | 132052 | 96314 |

- The option ids differ per innkeeper (96513 in Undercity, 96314 in Orgrimmar), so they are no signal. The icon is the
  same at both.
- The hearthstone option still shows at the inn the player hearthed to.
- `GetBindLocation()` said "Kargath" in Undercity and in Orgrimmar alike, so its value could not be tied to the inn
  the player stood at. Don't rely on it.

Conclusion: an innkeeper dialog is recognised in any language by an option with `icon == 132052` in
`C_GossipInfo.GetOptions()` on `GOSSIP_SHOW`. The icon is the only signal; there is no fallback. Not checked: a
non-innkeeper gossip NPC as a control. The icon is the binder icon, so no false positive is expected.

## Which client paths hide UISpecialFrames (2026-12-11)
- Escape (`ToggleGameMenu`) hides every shown frame in `UISpecialFrames` and opens the game menu only when it closed
  nothing.
- Opening the world map hides them too: confirmed in game (the window closed before the fix; with the re-open it
  "stays open").
- The game menu from the micro button, the flight map and the death (`PLAYER_DEAD`) are handled the same way. Which
  of them really hide the frames on this client is not confirmed yet: `/gg caught log 20 window.hidden` names the
  reason per hide.
- `GetTime()` is the same for everything within one frame, so a hide and a panel's `OnShow` in the same frame match by
  time; the decision waits one frame (`C_Timer.After(0)`), because the panel's `OnShow` can come after the hide.

## Dungeons: instance id, meeting stones, entrance pins (2026-12-11)
Found with `/ggd dungeon` (dev), deDE client, at the Blackrock Mountain meeting stone and inside Blackrock Spire
(details: `features/114-dungeon-duels-at-the-meeting-stone/evidence/stones.md`).

| Question | Answer |
|---|---|
| Which dungeon am I in | `GetInstanceInfo()` 8th value, readable inside: 229 Blackrock Spire, 389 Ragefire Chasm (the Classic map ids) |
| Position inside | `UnitPosition` and `C_Map.GetBestMapForUnit` give nothing inside |
| Meeting stone tooltip | a hovered stone shows "Versammlungsstein" and its dungeon's name (localized); `GameTooltip:GetTooltipData()` type 4, id nil |
| Dungeon entrance pins | `C_EncounterJournal.GetDungeonEntrancesForMap` exists but returns 0 pins (Burning Steppes, uiMap 1428) |
| Position at the stone | outside readable: uiMap, map x/y, world yards with continent |

Conclusion: inside, the instance id names the dungeon; outside, only a recorded position (with a uiMap) finds a
meeting stone. The stone's tooltip names the dungeon but only as localized text.
