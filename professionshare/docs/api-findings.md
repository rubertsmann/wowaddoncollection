# API findings for WoW Forever (interface 16001)

**Status: VERIFIED in game (build 1.60.1 / 70938, 2026-11-16), German client (deDE), character with Leatherworking,
Skinning, Cooking.** Source: `ProfessionShareProbeDB` plus a `/ps scan` / `/ps dump` run (screenshot in `screens-debug/`).

## What Forever provides (probe `apis` table)

| Need | API that exists | Legacy API (all absent) |
|---|---|---|
| Professions | `GetProfessions`, `GetProfessionInfo` | `GetNumSkillLines`, `GetSkillLineInfo` |
| Recipe IDs | `C_TradeSkillUI.GetAllRecipeIDs` (132 IDs returned for Cooking, includes unlearned) | `GetNumTradeSkills`, `GetTradeSkillInfo` |
| Recipe info | `C_TradeSkillUI.GetRecipeInfo` (has `learned`, `name`, `icon`, `hyperlink`, `categoryID`) | |
| Reagents | `C_TradeSkillUI.GetRecipeSchematic(id, false)` -> `reagentSlotSchematics[].reagents[]`, `quantityRequired`, `outputItemID` | `GetTradeSkillReagentInfo` etc. |
| Items | `C_Item.GetItemInfo`, `C_Item.GetItemNameByID`, `C_Item.GetItemIconByID`, `C_Item.GetItemCount`, `C_Item.RequestLoadItemDataByID` | `GetItemInfo`, `GetItemCount` |
| Spells | `C_Spell.GetSpellInfo` | |
| Addon comms | `C_ChatInfo.RegisterAddonMessagePrefix` / `SendAddonMessage` / `IsAddonMessagePrefixRegistered` | |
| Guild | `IsInGuild`, `GetNumGuildMembers`, `GetGuildRosterInfo`, `C_GuildInfo.GuildRoster` | `GuildRoster` |
| Timers | `C_Timer.After`, `C_Timer.NewTicker` | |

Conclusion: Forever is the modern (Mainline-style) API. `Core/Game/Api.lua` chooses the modern `C_TradeSkillUI` path at
runtime; the legacy branch is dead code on this client and can stay as a fallback.

## Facts the data model relies on

* `recipeID` is NOT a spell ID in the Classic sense but is stable and unique per recipe (e.g. 1263067 Eisenofen,
  2152 Leichtes Rüstungsset). Both classic-era IDs (2152, 9058) and new-style IDs (1229517) appear in one character.
* `GetAllRecipeIDs` lists every recipe of the profession; only those with `learned == true` are the character's.
  Scanner filters on `learned` (confirmed: 23 known out of 132 listed for Cooking, plus 12 + 1 for the others).
* Reagent entries are item IDs plus a required count (`quantityRequired`); names/icons are resolved separately via
  `C_Item`, and may be nil until the item data has loaded (use `RequestLoadItemDataByID`).
* Profession names are localized (here `Lederverarbeitung`, `Kürschnerei`, `Kochkunst`). The addon keys professions by
  localized name, so a guild with mixed client languages would show duplicates (known limitation).
* `TRADE_SKILL_CLOSE` fired in the probe; scans also ran from the profession-window events (`scan changed` log lines).
* Profession record: `{name, icon, skill, maxSkill, ...}`; Cooking 150/150, Leatherworking 35/75, Skinning 131/150.

## Not learned recipes (dev recipe list probe, feature 069, deDE, 2026-12-03)

Leatherworking window open, `devChecks.recipeList` in the Dev SavedVariables:

* `GetAllRecipeIDs`: 593 ids, 42 learned, 551 not learned, every one with `GetRecipeInfo`. It ignores the window's
  filter: `GetShowUnlearned()` was false and `GetFilteredRecipeIDs` gave 42 (the window's filtered view).
* For a not learned recipe `GetRecipeInfo` has `name`, `icon`, `hyperlink` (the crafted item), `categoryID`,
  `skillLineAbilityID`, `maxTrivialLevel` (300, 340, 125: the rank where it turns grey), `itemLevel`, `numSkillUps`,
  `craftable`. No field with the skill a recipe needs to learn, and no source.
* `GetRecipeSchematic(id, false)` gives `outputItemID` and the reagents for not learned recipes too (6 slots for a
  cloak); its `icon` is 0 (use the info's icon).
* `GetRecipeSourceText(id)` returns no value at all for the sampled recipes (it crashed a `tostring(...)` call).
* The list holds recipes that are probably not obtainable on Forever: two samples (461653, 461690, maxTrivialLevel 340,
  above the 300 cap, categoryID 0) look like recipes from another game mode; next to new Forever recipes (1263079
  Nähmaschine, 1263031 Gerbrahmen, categoryID 2574). So "listed by the client" is not "can be learned here".
* `GetTradeSkillLine` returned nothing (the scanner's fallback `GetBaseProfessionInfo` gives the name and rank).

### Recipe ids without a window (dev recipe id scan, ids 1-10000, no profession window open, 2026-12-03)

* `GetRecipeInfo(id)` answers for EVERY spell id, window or not: 4916 of 10000 ids have a name (spells, languages,
  weapon skills, "(OLD)"/"(TEST)" spells). `learned` is false for all of them outside the window, also for recipes
  the character knows (2152).
* `GetTradeSkillLineForRecipe(id)` names the skill line without a window: 700 ids. The craftable recipes sit on the
  "Classic" child skill lines: 2937 Alchemy 46, 2938 Blacksmithing 117, 2939 Cooking 47, 2940 Enchanting 24,
  2941 Engineering 60, 2942 First Aid 8, 2945 Leatherworking 89, 2946 Mining (smelting) 10, 2948 Tailoring 98;
  2943/2944/2947 are Fishing/Herbalism/Skinning ranks. The parent lines (164, 165, 171, ...) only hold the profession
  rank spells; other lines are class spells, languages, weapon skills, mounts.
* `GetRecipeSchematic(id, false)` gives the crafted item and reagents without a window (2152 -> 2304, 2318x1;
  enchants: reagents, no item). So the complete recipe data (skill line, item, reagents, name in the client's
  language) can be read from the client at any time; only "who can learn it where" is not in it.
* Full scan ids 1-1400000 (no window, 2000 ids per frame, ~16 s): 32486 spells, 3349 with a skill line, 2503 craftable
  recipes (skill line + item or reagents): Leatherworking 592, Blacksmithing 506, Tailoring 470, Engineering 275,
  Enchanting 262, Alchemy 196, Cooking 132, First Aid 32, Mining 17. Highest id 1306532. Outside the window
  `categoryID` and `maxTrivialLevel` are 0. The set contains recipes of other game modes (ids 429354-462227 and part of
  1213513-1226690), so it cannot tell which recipes exist on Forever.

## Trainer window (dev trainer probe, feature 069, deDE, 2026-12-03, Katoom der Angler, npc 14740)

* Classic trainer API is present: `GetNumTrainerServices`, `GetTrainerServiceInfo` (name, "available"/"unavailable"/
  "used", icon, ...), `GetTrainerServiceSkillReq` (skill name, rank, met), `GetTrainerServiceLevelReq`,
  `GetTrainerServiceCost` (copper), `GetTrainerServiceItemLink` (the crafted item, when there is one),
  `GetTrainerServiceSkillLine`, `Get/SetTrainerServiceTypeFilter`, `IsTradeskillTrainer`; plus `C_Trainer.GetTrainerType`
  and `C_TooltipInfo.GetTrainerService`. `SetTrainerServiceTypeFilter(name, 1)` or `0` raises "Missing on/off parameter"
  (live journal, 2026-12-25): pass true / false.
* The tooltip spell of a service IS the recipe id: hidden tooltip `SetTrainerService(i)` + `GetSpell()` and
  `C_TooltipInfo.GetTrainerService(i).id` both gave 1229745 (Fischglas, skill line 2943) and 7731 (the Fishing rank).
  So a trainer gives recipe id, skill to learn (20 for Fischglas), cost and the trainer's npc id (`UnitGUID("npc")`).

* Second run (Arthur Moore, Leatherworking trainer, npc 4588, Undercity map 1458 at 70.4 57.9): 14 services, every one a
  recipe by its tooltip spell (3764, 3818, 9193, ...), skill to learn per service (120, 125, ...), cost 450-675.
  `C_Map.GetBestMapForUnit("player")` + `GetPlayerMapPosition` give the place.

## Recipe items (dev recipe item probe, feature 069, deDE, 2026-12-03, vendor Joseph Moore npc 4589, bags)

* `GetItemSpell(recipeItem)` gives the generic learning spell 402265 "Erlernen" for every recipe item: it does NOT
  name the recipe. No `C_TradeSkillUI` function maps a recipe item to its recipe.
* The tooltip has what is needed: the crafted item's tooltip (when the recipe makes an item), "Benutzen: Lehrt Euch
  ... herzustellen", and "Benötigt Lederverarbeitung (165)" (profession and skill to learn; red when not met).
* Mapping by name against the recipe scan: the item name after "Muster: " / "Rezept: " equals the recipe name for 3 of
  4 (Mystisches/Kraftvolles mittleres Rüstungsset -> 1255124/1255123, Trunk der Traumvision -> 11468); it failed for
  "Grünwelpen-Armschienen" (recipe spelled "Grünwelpenarmschienen"). The crafted item name in the tooltip
  (Grünwelpen-Armschienen) matches the recipe's crafted item, so: name, then crafted item, then the profession from
  "Benötigt <profession> (n)" to break ties.
* Vendor prices: `GetMerchantItemInfo` (2520 copper for the cloak pattern, 450 for the sets); npc id from `UnitGUID("npc")`.

## Player names (VERIFIED from a user export, 2026-11-16, build 1.60.1 / 70938)

Characters on Forever have a **first name and a surname**. Values from one client (dev build 0.4.1, German client):

| Call | Returned |
|---|---|
| `UnitName("player")` | `"Dorn"`, `"Vask"`: the surname comes in the 2nd value (retail: realm, nil for the player) |
| `UnitFullName("player")` | `"Dorn"`, `"Vask"` |
| `GetRealmName()` / `GetNormalizedRealmName()` | `"CAMWOW EU4 Realm 5 PvE"` / `"CAMWOWEU4Realm5PvE"` (one realm for the whole guild); **since 2026-11-21 both return nothing** (`/run print(GetNormalizedRealmName(), "\|", GetRealmName())` printed only the bar). Names are then realm-free; the name check shows it as "normalized" |
| `GetGuildRosterInfo(i)` | `"Dorn Vask"`, `"Mira Holt"`, ...: **first name + space + surname, no realm suffix** |
| `CHAT_MSG_ADDON` sender (own GUILD echo) | `"Dorn Vask"` |
| `Ambiguate("Dorn-CAMWOWEU4Realm5PvE", "none")` | `"Dorn"` |

Consequence: a player's identity is `"First Surname"`. Building it as `UnitName() .. "-" .. GetNormalizedRealmName()` (what
0.4.0 did) gives `"Dorn-<realm>"`, which no other source ever uses. Handled in `Api.MyBaseName` / `Utility.CanonicalName` (feature 008).
Not yet verified: whether a whisper addressed to `"First Surname"` is delivered (the trace shows it as `(to Mira Holt)`;
pulls fall back to the guild channel if not).

## Blocked for addons (found in game 2026-11-16)

* `C_TradeSkillUI.OpenTradeSkill(skillLineID)` exists, but calling it from addon code opens nothing and shows the red
  message "Interface-Aktion auf Grund eines Addons fehlgeschlagen" (inferred from the user report, no taint log read).
  `pcall` still returns success because a blocked call raises no Lua error. Professions must be opened by a real click:
  a `SecureActionButtonTemplate` with `type=macro`, `macrotext="/cast <profession>"` (feature 005).
* A profession's recipe list is only readable while that profession's window is open; there is no passive way to read it.
* `GetProfessionInfo` returns the icon as 2nd value (used only for local buttons).

## Item and spell data (dev item probe, feature 011, client 1.60.1 build 70938, deDE, 2026-11-16)

* Only the namespaced APIs exist: `C_Item.GetItemInfoInstant`, `C_Item.GetItemInfo`, `C_Item.GetItemClassInfo`,
  `C_Item.GetItemSubClassInfo`, `C_Item.GetItemSpell`, `C_Item.GetItemStats`, `C_Item.GetItemInventoryTypeByID`,
  `C_Spell.GetSpellInfo`, `C_Spell.GetSpellDescription`, `C_Spell.RequestLoadSpellData`. The old globals
  (`GetItemInfo`, `GetItemInfoInstant`, `GetItemSpell`, `GetSpellDescription`, `GetItemStats`, `GetItemClassInfo`,
  `GetSpellInfo`) are **nil**.
* `C_Item.GetItemInfoInstant` returns id, type name, subtype name, equipLoc (`INVTYPE_HEAD` ...; `_G[equipLoc]` is the
  localized slot), icon, classID, subClassID. Consumable subclasses are specific: 5 = food and drink, 6 = item
  enhancement, 8 = other (camp items). Trade goods 7:6 = leather, quiver 11:2 / ammo pouch 11:3.
* `C_Item.GetItemStats(link)` keys are language independent (`ITEM_MOD_AGILITY_SHORT`, `RESISTANCE0_NAME`).
* Buff food: `C_Item.GetItemSpell` -> spell id; `C_Spell.GetSpellDescription` holds the full effect text
  ("... erhaltet 15 Min. lang 1 Beweglichkeit"). Plural markup `|4Sek.:Sek.;` can appear and must be stripped.
* `C_TooltipInfo.GetItemByID(id).lines[i].leftText` works directly (`TooltipUtil.SurfaceArgs` is nil and not needed);
  same text as a hidden `GameTooltip` scan, but plural markup stays raw.
* Profession window filters: legacy `GetTradeSkillSubClasses` / `GetTradeSkillInvSlots` are nil;
  `C_TradeSkillUI.GetCategories` / `GetCategoryInfo` exist (contents not probed yet).
* UI: `MenuUtil.CreateCheckboxContextMenu`, `MenuUtil.CreateRadioContextMenu`, `WowStyle1DropdownTemplate`,
  `WowStyle1FilterDropdownTemplate`, `SearchBoxTemplate`, `UIDropDownMenuTemplate` all exist.

## Enchant recipes (feature 017, 2026-11-18)

* The recipe id of an enchant is its classic spell id (13419 = Enchant Cloak - Minor Agility, 7418, 7426, 7428, 7771,
  7786 seen in a live guild catalog). Read in game with the dev fake enchanter (deDE, 2026-11-18, `window.effectProbe` log):
  * `C_Spell.GetSpellDescription(id)` returns nil on the first call (spell not loaded yet) and the effect text once
    loaded: 7771 -> "Einen Umhang dauerhaft so verzaubern, dass er die Rüstung um 10 erhöht.".
  * The `spell:<id>` and `enchant:<id>` tooltips (identical) hold only the name, "Werkzeuge: <rod>" and "Reagenzien: ..."
    (with colour codes) before the load; after it the description is their last line. Not usable as an effect source.

## Still unverified

* Whether the scan data survives for professions that were not opened since login (scanner needs the window open once).
* Addon-message delivery between two real characters (needs another online guild member), including the throttle limits.
