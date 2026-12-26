local addonName, addon = ...

-- AzeCaught's client side: watching units (found NPCs, kills, deaths), the rope icon on nameplates, the throw
-- (icon, key binding, /gg catch), the active-time ticker, publishing my companion to the guild, the guild board payout and
-- the /gg caught diagnostics. Game logic stays in Core/Minigames/AzeCaught.lua (pure); WoW reads go through Core/Game/Api.lua.
-- Everything here writes to the AzeCaught journal (/gg caught log) so a problem on a player's machine can be followed.
---@class CatcherModule
local Catcher = {}
addon.Catcher = Catcher

local AzeCaught, Api = addon.AzeCaught, addon.Api
local Text, Format = addon.Text, addon.Locale.Format

local ROPE_ICON = "Interface\\Icons\\INV_Misc_Rope_01"
local ROPE_FALLBACK = "Interface\\Icons\\Ability_Hunter_BeastTaming"
Catcher.ROPE_ICON = ROPE_ICON
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
Catcher.CIRCLE_MASK = CIRCLE_MASK
local ICON_SIZE = 26
local ROPE_COLOR = { 0.78, 0.58, 0.3 }
local ROPE_DELAY = 0.35             -- seconds from the wind-up on the player to the lasso on the target
local PLAYER_SCREEN_HEIGHT = 0.42   -- the player's character stands about here (share of the screen height, centred)
local FRONT_RISE = 0.2              -- no nameplate: the lasso lands this share of the screen height above the player
local LANDING_DROP = 18             -- the lasso lands this far below the target's nameplate (on its body)
local LANDING_LINGER = 0.9          -- seconds the landing pin stays on the plate (then it lets go of it)
-- the icon while a throw is armed ("catch mode"): a net instead of the rope
local CATCH_ICON = "Interface\\Icons\\Ability_Ensnare"
Catcher.CATCH_ICON = CATCH_ICON
-- the creature library notes learned names in the client's language
addon.CreatureLibrary.clientLocale = (function() local ok, code = pcall(GetLocale) return ok and code or nil end)()
local SHAKE_SECONDS = 1.0           -- the armed icon shakes this long before the window ends
local SHAKE_MAXIMUM = 5             -- pixels at the very end
local ARROW_TEXTURE = "Interface\\Buttons\\UI-MicroStream-Red"            -- a red arrow pointing down
local ARROW_FALLBACK = "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up"
local ARROW_SIZE = 30
local SNAP_SOUNDS = { "IG_QUEST_LOG_ABANDON_QUEST", "IG_MAINMENU_OPTION_CHECKBOX_OFF" }
local PUBLISH_MINIMUM_GAP = 30     -- seconds between published updates of my companion
local PUBLISH_EVERY = 300          -- and at least this often while a companion is active
local MAXIMUM_NOTED = 500

Catcher.unitByGuid = {}     -- nameplate unit token by GUID
Catcher.icons = {}          -- rope icon button by unit token
Catcher.noted = {}          -- GUIDs whose unit details were read (cleared when it grows past MAXIMUM_NOTED)
Catcher.fought, Catcher.foughtCount = {}, 0   -- GUID -> NPC id of enemies that fought me (their death is a kill)
Catcher.foughtLevel = {}   -- GUID -> { level?, hidden? } of an enemy in Catcher.fought, the first level read while it fought me
Catcher.notedCount = 0
Catcher.lastClock = nil
Catcher.lastPublish = -math.huge
Catcher.dirty = false
Catcher.anchorFailures = 0
Catcher.lastZones = {}
Catcher.started = false
Catcher.dumps = {}          -- full unit dumps taken at the throw, by GUID (logged on a catch; the dead unit is often gone)
Catcher.hintPrinted = false -- the chat line that goes with the first red arrow (once per session)
Catcher.forceHint = false   -- dev: show the arrow regardless (/ggd caught hint)

local me = addon.Utility.Me
local now = addon.Utility.Now
local money = addon.Model.MoneyWords

------------------------------------------------------------------ display capture

-- How often the NPC id is loaded to find the look whose model matches the unit's (the client picks one of the NPC's
-- looks per load, e.g. male or female).
Catcher.DISPLAY_TRIES = 6

local captureModel
---@return table|nil model a hidden PlayerModel
local function hiddenModel()
    if not captureModel then
        local ok, model = pcall(CreateFrame, "PlayerModel", nil, UIParent)
        if not ok or not model then return nil end
        pcall(model.SetSize, model, 1, 1); pcall(model.SetPoint, model, "TOPLEFT", UIParent, "BOTTOMRIGHT", 10, -10)
        captureModel = model
    end
    return captureModel
end

---@param model table
---@param method string
---@param low integer
---@return integer|nil
local function readInteger(model, method, low)
    if not model[method] then return nil end
    local ok, value = pcall(model[method], model)
    return ok and addon.Utility.SafeInteger(value, low, AzeCaught.MAXIMUM_ID) or nil
end

-- A look of NPC `npcID`: the client is asked to load the NPC up to DISPLAY_TRIES times, and the first look whose model
-- file is `wantFile` wins (without `wantFile`: the first look). Returns the display id (or nil), whether it matched
-- `wantFile`, and the loads it took.
---@param npcID integer
---@param wantFile? integer
---@return integer|nil display
---@return boolean matched
---@return integer tries
function Catcher.CreatureDisplay(npcID, wantFile)
    local model = hiddenModel()
    if not model or not model.SetCreature or not addon.Utility.SafeInteger(npcID, 1, AzeCaught.MAXIMUM_ID) then return nil, false, 0 end
    return AzeCaught.PickDisplay(function()
        if model.ClearModel then pcall(model.ClearModel, model) end
        pcall(model.SetCreature, model, npcID)
        return readInteger(model, "GetDisplayInfo", 1), readInteger(model, "GetModelFileID", 1)
    end, wantFile, Catcher.DISPLAY_TRIES)
end

-- The CreatureDisplayInfo id of a unit (its own look: male or female, colour), or nil. Read through a hidden model:
-- SetUnit + GetDisplayInfo; where the client answers 0 there, the NPC id is loaded until the model file is the unit's.
---@param unit string
---@return integer|nil
function Catcher.CaptureDisplay(unit)
    local model = hiddenModel()
    if not model then return nil end
    pcall(model.SetUnit, model, unit)
    local own = readInteger(model, "GetDisplayInfo", 1)
    local unitFile = readInteger(model, "GetModelFileID", 1)
    local display, matched, tries = own, own ~= nil, 0
    local guid = not own and Api.UnitGuid(unit)
    local npcID = guid and AzeCaught.NpcIDFromGuid(guid)
    if npcID then display, matched, tries = Catcher.CreatureDisplay(npcID, unitFile) end
    AzeCaught.Journal("DEBUG", "found.display", display and "a display id was read" or "no display id could be read",
        { unit = unit, npc = npcID, display = display, own = own ~= nil, file = unitFile, matched = matched, tries = tries })
    return display
end

-- Gives every companion without a look one (the first the client loads for its NPC), so it no longer changes between
-- loads. A companion that got none is tried once per session. Returns how many got one.
---@return integer
function Catcher.FillDisplays()
    if addon.Store.db.readonly then return 0 end
    Catcher.displayTried = Catcher.displayTried or {}
    local filled = 0
    for _, companion in ipairs(AzeCaught.WithoutDisplay()) do
        if not Catcher.displayTried[companion.uid] then
            Catcher.displayTried[companion.uid] = true
            local display, _, tries = Catcher.CreatureDisplay(companion.npc)
            AzeCaught.Journal("DEBUG", "companion.display.fill", display and "a companion without a look got one" or "no look could be loaded",
                { uid = companion.uid, npc = companion.npc, display = display, tries = tries })
            if display and AzeCaught.SetDisplay(companion.uid, display) then filled = filled + 1 end
        end
    end
    if filled > 0 then
        addon.Events.Fire("CAUGHT_CHANGED")
        Catcher.PublishSoon(true)
    end
    return filled
end

------------------------------------------------------------------ found NPCs
-- No combat log on this client (forbidden for addons, see Core/Game/Api.lua): an NPC counts as fought when it has the player
-- on its threat list (UNIT_THREAT_LIST_UPDATE, the target, nameplates) or when the rope is thrown at it.

-- Notes a hostile NPC from a unit token (level, rarity, display). Reads the unit's details only once per GUID; values
-- the client hides (secrets) are learned later from another sighting.
---@param unit string
---@return UnitSnapshot|nil
function Catcher.NoteUnit(unit)
    local snapshot = Api.UnitSnapshot(unit)
    if not snapshot or not snapshot.npc or snapshot.hostile == false then return snapshot end
    if not Catcher.fought[snapshot.guid] then
        Catcher.foughtCount = Catcher.foughtCount + 1
        if Catcher.foughtCount > MAXIMUM_NOTED then Catcher.fought, Catcher.foughtCount, Catcher.foughtLevel = {}, 1, {} end
        Catcher.fought[snapshot.guid] = snapshot.npc
    end
    if not Catcher.foughtLevel[snapshot.guid] and (snapshot.hiddenLevel or snapshot.level) then
        -- a hidden level ("??") reads as my level + 10 in the snapshot: only the flag is kept
        Catcher.foughtLevel[snapshot.guid] = snapshot.hiddenLevel and { hidden = true } or { level = snapshot.level }
    end
    if Catcher.noted[snapshot.guid] then return snapshot end
    if snapshot.name and snapshot.level then   -- complete: no need to read this GUID again
        Catcher.notedCount = Catcher.notedCount + 1
        if Catcher.notedCount > MAXIMUM_NOTED then Catcher.noted, Catcher.notedCount = {}, 1 end
        Catcher.noted[snapshot.guid] = true
    end
    local entry = AzeCaught.State().collection[snapshot.npc]
    -- the look is read for a new NPC, and while a companion of it has a look whose gender is not known yet
    local display = (not entry or entry.disp == 0 or AzeCaught.WantsLook(snapshot.npc)) and Catcher.CaptureDisplay(unit) or nil
    AzeCaught.NoteFound({ npc = snapshot.npc, name = snapshot.name, level = snapshot.level, hidden = snapshot.hiddenLevel, guid = snapshot.guid,
        classification = snapshot.classification, display = display, stats = Api.UnitStats(unit) }, now())
    return snapshot
end

-- An enemy that fought me died? Counts the kill once (Seen tab) and fires ENEMY_KILLED with its NPC id, the clock and
-- the level it showed (level, hidden). Returns true when it counted.
---@param unit string
---@return boolean
function Catcher.CheckKill(unit)
    local guid = Api.UnitGuid(unit)
    local npcID = guid and Catcher.fought[guid]
    if not npcID or not Api.IsDead(unit) then return false end
    local shown = Catcher.foughtLevel[guid] or {}
    Catcher.fought[guid], Catcher.foughtLevel[guid] = nil, nil
    if not AzeCaught.NoteKill(guid, npcID, now()) then return false end
    addon.Events.Fire("CAUGHT_CHANGED")
    addon.Events.Fire("ENEMY_KILLED", npcID, Api.Clock(), shown.level, shown.hidden)
    return true
end

-- Notes `unit` when it is fighting the player.
---@param unit string
function Catcher.NoteIfFighting(unit)
    if Api.IsFightingMe(unit) then Catcher.NoteUnit(unit) end
end

-- The unit token currently showing `guid` (UnitTokenFromGUID, else nameplate/target/softenemy/mouseover/focus), or nil.
---@param guid string
---@return string|nil
function Catcher.UnitFor(guid)
    local unit = Api.UnitTokenFromGuid(guid)
    if unit then return unit end
    if Catcher.unitByGuid[guid] then return Catcher.unitByGuid[guid] end
    for _, candidate in ipairs({ "target", "softenemy", "mouseover", "focus" }) do
        if Api.UnitGuid(candidate) == guid then return candidate end
    end
    return nil
end

------------------------------------------------------------------ death watch (thrown GUIDs only)

-- `unit` died? (dead flag, or health 0 when readable). Only GUIDs with an armed throw are looked at.
---@param unit string
function Catcher.CheckDeath(unit)
    local guid = Api.UnitGuid(unit)
    if not guid or not AzeCaught.throws[guid] then return end
    local dead = Api.IsDead(unit)
    local snapshot = Api.UnitSnapshot(unit)
    if dead == nil and snapshot and snapshot.health == 0 then dead = true end
    if dead then
        AzeCaught.Journal("DEBUG", "death.seen", "a thrown-at NPC was seen dead", { guid = guid, unit = unit })
        Catcher.OnDeath(guid, snapshot and snapshot.name or nil)
    end
end

local pollRunning = false
-- While a throw is armed, look for its NPC 5 times a second (the health event is not sent everywhere). A throw whose
-- window ended without a seen death is journaled, ended (AzeCaught.EndLateThrows) and snaps (Catcher.OnTooSlow).
function Catcher.PollThrows()
    pollRunning = false
    local clock = Api.Clock()
    local any = false
    for guid, throw in pairs(AzeCaught.throws) do
        local age = clock - throw.at
        any = true
        local unit = Catcher.UnitFor(guid)
        if unit then Catcher.CheckDeath(unit) end
        if age > AzeCaught.CATCH_WINDOW and AzeCaught.throws[guid] then
            AzeCaught.Journal("INFORMATION", "death.notSeen", "no death was seen inside the catch window",
                { guid = guid, npc = throw.npc, unitVisible = unit ~= nil })
        end
    end
    -- killed too slow: at the window's end the rope snaps (icon gone with a burst)
    for _, late in ipairs(AzeCaught.EndLateThrows(clock)) do
        if late.again then Catcher.OnSecondChance(late.guid, late.name) else Catcher.OnTooSlow(late.guid, late.name) end
    end
    if any and C_Timer then pollRunning = true; C_Timer.After(0.2, function()
        addon.Log.Protected("caught.poll", "the throw poll failed", Catcher.PollThrows)
    end) end
end

local function startPoll()
    if not pollRunning then Catcher.PollThrows() end
end

------------------------------------------------------------------ throwing and catching

-- (literal Text[...] keys, so the locale test sees every key)
---@param reason string|nil
---@return string
local function throwRefusalText(reason)
    if reason == "cooldown" then return Text["The rope is not ready yet."] end
    if reason == "rosterfull" then return Text["Your roster is full: release a companion first."] end
    if reason == "rolled" then return Text["You already tried to catch this one."] end
    if reason == "dead" then return Text["It is already dead."] end
    if reason == "thrown" then return Text["You already threw the rope at this one."] end
    if reason == "tapped" then return Text["Someone else tagged this one: only your own kills can be caught."] end
    if reason == "nofight" then return Text["It is not fighting you: attack it first."] end
    return Text["Only NPCs can be caught."]
end

-- Throws the rope at `unit` (default target). Feedback in chat; every outcome is in the journal.
---@param unit? string
---@return boolean thrown
function Catcher.Throw(unit)
    unit = unit or "target"
    if Api.InDungeon() then
        local text = Text["Catching does not work in dungeons and raids."]
        Api.ShowOverlay(text)
        addon.Print(text)
        AzeCaught.Journal("DEBUG", "throw.refused", "a throw was refused", { reason = "instance", unit = unit })
        return false
    end
    local snapshot = Api.UnitSnapshot(unit)
    if not snapshot then
        addon.Print(Text["No target to throw the rope at."])
        AzeCaught.Journal("DEBUG", "throw.refused", "a throw was refused", { reason = "nounit", unit = unit })
        return false
    end
    if snapshot.hostile == false then
        addon.Print(Text["Only hostile NPCs can be caught."])
        AzeCaught.Journal("DEBUG", "throw.refused", "a throw was refused", { reason = "friendly", unit = unit, guid = snapshot.guid })
        return false
    end
    -- the look of this very creature: the companion keeps it (an NPC id can be male or female)
    local display = snapshot.npc and Catcher.CaptureDisplay(unit) or nil
    if snapshot.npc then
        AzeCaught.NoteFound({ npc = snapshot.npc, name = snapshot.name, level = snapshot.level, hidden = snapshot.hiddenLevel,
            classification = snapshot.classification, display = display, stats = Api.UnitStats(unit) }, now())
    end
    local thrown, reason = AzeCaught.Throw({ guid = snapshot.guid, health = snapshot.health, name = snapshot.name,
        level = snapshot.level, classification = snapshot.classification, display = display,
        tapDenied = snapshot.tapDenied, fighting = snapshot.fighting, map = Api.PlayerMapID() }, Api.PlayerLevel(), Api.Clock(), now())
    local name = addon.Utility.ChatSafe(snapshot.name or AzeCaught.State().collection[snapshot.npc or 0] and AzeCaught.State().collection[snapshot.npc].n or "?")
    if thrown then
        Catcher.PlayRopeEffect(unit)
        Catcher.dumps[snapshot.guid] = { at = Api.Clock(), values = Api.UnitDump(unit) }
        startPoll()
        addon.Print(Format(Text["Rope thrown at {name}: kill it within {seconds} seconds!"], { name = name, seconds = AzeCaught.CATCH_WINDOW }))
        Api.PlaySound(Api.SoundKitFor({ "IG_ABILITY_ICON_DROP", "IG_MAINMENU_OPTION_CHECKBOX_ON" }))
    elseif reason == "health" then
        addon.Print(Format(Text["{name} is not weak enough yet (at most {percent}% health)."],
            { name = name, percent = math.floor(AzeCaught.THROW_HEALTH * 100) }))
    else
        addon.Print(throwRefusalText(reason))
    end
    Catcher.RefreshIcons()
    return thrown and true or false
end

-- Why a trap was refused, as text for the player.
---@param reason string
---@return string
local function trapRefusalText(reason)
    if reason == "tier" then return Text["This trap is too weak for this enemy."] end
    if reason == "faction" then return Text["This trap does not work on your own faction."] end
    if reason == "none" then return Text["You have none of these left."] end
    if reason == "readonly" then return Text["Saved data is read-only in this session."] end
    if reason == "instance" then return Text["Catching does not work in dungeons and raids."] end
    if reason == "nounit" then return Text["No target to throw the rope at."] end
    if reason == "friendly" then return Text["Only hostile NPCs can be caught."] end
    return throwRefusalText(reason)
end
Catcher.TrapRefusalText = trapRefusalText

-- Uses the trap `itemID` on `unit` (default target): caught at once, the trap is used up. Feedback in chat and as
-- the red error text on a refusal; the trap is kept then.
---@param unit? string
---@param itemID string
---@return boolean caught
function Catcher.UseTrap(unit, itemID)
    unit = unit or "target"
    local function refuse(reason, details)
        local text = trapRefusalText(reason)
        Api.ShowOverlay(text)
        addon.Print(text)
        AzeCaught.Journal("DEBUG", "trap.refused", "a trap was refused", details or { reason = reason, unit = unit })
        return false
    end
    if Api.InDungeon() then return refuse("instance", { reason = "instance", unit = unit }) end
    local snapshot = Api.UnitSnapshot(unit)
    if not snapshot then return refuse("nounit") end
    if snapshot.hostile == false then return refuse("friendly") end
    local display = snapshot.npc and Catcher.CaptureDisplay(unit) or nil
    if snapshot.npc then
        AzeCaught.NoteFound({ npc = snapshot.npc, name = snapshot.name, level = snapshot.level, hidden = snapshot.hiddenLevel,
            classification = snapshot.classification, display = display, stats = Api.UnitStats(unit) }, now())
    end
    local ok, result = addon.Items.Use(itemID, { myName = me(), now = now(), clock = Api.Clock(),
        target = { guid = snapshot.guid, health = snapshot.health, name = snapshot.name, level = snapshot.level,
            classification = snapshot.classification, display = display, tapDenied = snapshot.tapDenied, fighting = snapshot.fighting,
            faction = snapshot.faction, myFaction = Api.PlayerFaction(), map = Api.PlayerMapID() } })
    if not ok then return refuse(result, { reason = result, unit = unit, item = itemID }) end
    local item = addon.Items.Get(itemID)
    local npcName = addon.Utility.ChatSafe(snapshot.name or "?")
    -- the trap is gone: the message comes before anything that could fail
    addon.Print("|cff66ff66" .. Format(Text["{item}: you caught {name}! (+{gold})"], { item = item.name, name = npcName,
        gold = money(result.reward) }) .. "|r")
    if result.companion then
        addon.Print(Format(Text["{name} is now your companion."], { name = npcName }))
        Catcher.lastZones = {}
        Catcher.PublishSoon(true)
    elseif result.boxed then
        addon.Print(Format(Text["{name} went into your companion box: your party is full."], { name = npcName }))
    end
    addon.Log.Protected("catcher.trapEffect", "the trap's rope effect failed", Catcher.PlayRopeEffect, unit)
    Api.PlaySound(Api.SoundKitFor({ "UI_EPICLOOT_TOAST", "LOOTWINDOWCOINSOUND", "IG_QUEST_LIST_COMPLETE" }))
    addon.Events.Fire("CAUGHT_CHANGED")
    addon.Events.Fire("ITEMS_CHANGED")
    Catcher.RefreshIcons()
    return true
end

---@param guid string|nil
---@param name string|nil
function Catcher.OnDeath(guid, name)
    local throw = guid and AzeCaught.throws[guid]
    if not throw then return end
    name = name or throw.name or Catcher.KnownName(throw.npc)
    local result, reason = AzeCaught.OnDeath(guid, me(), Api.Clock(), now(), Api.Random)
    local npcName = addon.Utility.ChatSafe(name or "?")
    if result and result.caught then
        Catcher.LogCatchDump(guid, result)
        addon.Print("|cff66ff66" .. Format(Text["You caught {name}! (+{gold})"], { name = npcName, gold = money(result.reward) }) .. "|r"
            .. (result.first and (" " .. Text["(Your first catch always succeeds.)"]) or ""))
        if result.companion then   -- the party had room: the catch joined it
            addon.Print(Format(Text["{name} is now your companion."], { name = npcName }))
            Catcher.lastZones = {}
            Catcher.PublishSoon(true)
        elseif result.boxed then
            addon.Print(Format(Text["{name} went into your companion box: your party is full."], { name = npcName }))
        end
        Api.PlaySound(Api.SoundKitFor({ "UI_EPICLOOT_TOAST", "LOOTWINDOWCOINSOUND", "IG_QUEST_LIST_COMPLETE" }))
        addon.Events.Fire("CAUGHT_CHANGED")
    elseif result then
        addon.Print(Format(Text["{name} slipped out of the rope ({percent}% chance, killed {seconds} s after the throw)."],
            { name = npcName, percent = ("%.1f"):format(result.chance * 100), seconds = ("%.1f"):format(result.elapsed or 0) }))
        Catcher.PlayFailEffect("escape", Catcher.UnitFor(guid))
    elseif reason == "late" then
        Catcher.OnTooSlow(guid, name, true)
        return
    end
    Catcher.RefreshIcons()
end

-- The name the collection learned for NPC `npcID`, or nil.
---@param npcID integer|nil
---@return string|nil
function Catcher.KnownName(npcID)
    local entry = npcID and AzeCaught.State().collection[npcID]
    local known = entry and entry.n
    return type(known) == "string" and known ~= "" and known ~= "?" and known or nil
end

-- The catch window ended before the NPC died: the rope snaps where the icon was, the icon goes with a small burst (the
-- NPC counts as rolled).
---@param guid string
---@param name string|nil
---@param died? boolean it died, just after the window
function Catcher.OnTooSlow(guid, name, died)
    addon.Print(Format(Text["Too slow: the rope slipped off {name}."], { name = addon.Utility.ChatSafe(name or "?") }))
    Catcher.PlayFailEffect("snap", Catcher.UnitFor(guid))
    AzeCaught.Journal("DEBUG", "throw.snap", "the rope snapped (killed too slow)", { guid = guid, died = died == true })
    Catcher.RefreshIcons()
end

-- The rope slipped off, but the Second Chance charm allows one more throw at the same NPC: the icon comes back.
---@param guid string
---@param name string|nil
function Catcher.OnSecondChance(guid, name)
    addon.Print(Format(Text["Second Chance: throw once more at {name}."], { name = addon.Utility.ChatSafe(name or "?") }))
    Catcher.PlayFailEffect("snap", Catcher.UnitFor(guid))
    AzeCaught.Journal("DEBUG", "throw.again", "the rope slipped off, a second throw is allowed", { guid = guid })
    Catcher.RefreshIcons()
end

-- Writes everything the client told about a caught NPC (taken at the throw) into the journal, with the roll.
---@param guid string
---@param result RollResult
function Catcher.LogCatchDump(guid, result)
    local stored = Catcher.dumps[guid]
    Catcher.dumps[guid] = nil
    local details = {}
    for key, value in pairs(stored and stored.values or {}) do details[key] = value end
    details.rollChance = ("%.4f"):format(result.chance or 0)
    details.roll = ("%.4f"):format(result.roll or 0)
    details.reward = result.reward
    details.dumpedAtThrow = stored ~= nil
    if not stored then details.npc = result.npc end
    AzeCaught.Journal("INFORMATION", "catch.dump", "everything the client told about the caught NPC (at the throw)", details)
end

-- The key binding's names for a build. Live and dev each load their own Bindings.xml (the dev one is generated by
-- tools/pipeline/deploy.py from the live one, with the three swaps in tools/pipeline.json dev.replace), so both can be installed side by side: the client
-- refuses a binding name that is loaded twice.
---@param isDevelopment boolean
---@return { header: string, name: string, func: string }
function Catcher.BindingNames(isDevelopment)
    local suffix = isDevelopment and "DEV" or ""
    return { header = "GUILDGAMES" .. suffix, name = "AZECAUGHT_THROW" .. (isDevelopment and "_DEV" or ""),
        func = (isDevelopment and "GuildGamesDev" or "GuildGames") .. "AzeCaughtThrow" }
end

-- the key binding and its labels (Options > Key Bindings > AddOns)
local BINDING = Catcher.BindingNames(addon.IS_DEVELOPMENT_BUILD == true)
_G[BINDING.func] = function() addon.Log.Protected("caught.throw", "the throw binding failed", Catcher.Throw, "target") end
_G["BINDING_HEADER_" .. BINDING.header] = addon.TITLE or "AzeCaught"
_G["BINDING_NAME_" .. BINDING.name] = Text["AzeCaught: throw rope at target"]

------------------------------------------------------------------ rope icon on nameplates

-- How hard the armed icon shakes with `remaining` seconds of the catch window left: 0 until SHAKE_SECONDS before the
-- end, then rising to SHAKE_MAXIMUM pixels.
---@param remaining number
---@return number pixels
function Catcher.ShakeAmplitude(remaining)
    remaining = tonumber(remaining) or math.huge
    if remaining >= SHAKE_SECONDS then return 0 end
    local progress = addon.Utility.Clamp(1 - remaining / SHAKE_SECONDS, 0, 1)
    return 1 + (SHAKE_MAXIMUM - 1) * progress * progress
end

-- Moves the icon's picture, ring and glow by a random offset of up to `amplitude` pixels (0: back in place). Only the
-- textures move; the button keeps its one anchor on the nameplate.
---@param button table
---@param amplitude number
function Catcher.ShakeIcon(button, amplitude)
    if amplitude <= 0 and not button.shaken then return end
    local x = amplitude > 0 and (math.random() * 2 - 1) * amplitude or 0
    local y = amplitude > 0 and (math.random() * 2 - 1) * amplitude or 0
    button.shaken = amplitude > 0
    button.texture:ClearAllPoints()
    button.texture:SetPoint("TOPLEFT", x, y); button.texture:SetPoint("BOTTOMRIGHT", x, y)
    button.border:ClearAllPoints()
    button.border:SetPoint("TOPLEFT", x - 3, y + 3); button.border:SetPoint("BOTTOMRIGHT", x + 3, y - 3)
    button.glow:ClearAllPoints(); button.glow:SetPoint("CENTER", x, y)
end

---@param unit string
---@return table button
local function iconFor(unit)
    local button = Catcher.icons[unit]
    if button then return button end
    -- a round icon (circle mask) on a round ring that glows gold while a throw is armed
    button = CreateFrame("Button", nil, UIParent)
    button:SetSize(ICON_SIZE, ICON_SIZE); button:SetFrameStrata("MEDIUM"); button:Hide()
    local function round(texture)
        pcall(function()
            local mask = button:CreateMaskTexture()
            mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(texture)
            texture:AddMaskTexture(mask)
        end)
    end
    -- the glow behind the ring: gold and steady while a throw is armed
    local glow = button:CreateTexture(nil, "BACKGROUND", nil, -1); glow:SetPoint("CENTER")
    glow:SetColorTexture(1, 1, 1, 1)
    pcall(glow.SetBlendMode, glow, "ADD")
    round(glow)
    glow:Hide()
    button.glow = glow
    -- the ring: plain before the throw, then green -> yellow -> red as the catch chance falls
    local border = button:CreateTexture(nil, "BACKGROUND"); border:SetPoint("TOPLEFT", -3, 3); border:SetPoint("BOTTOMRIGHT", 3, -3)
    border:SetColorTexture(0.05, 0.05, 0.05, 0.9)
    round(border)
    button.border = border
    -- the first-throw hint: a glowing red arrow above the icon, pointing down at it, bobbing
    local arrowGlow = button:CreateTexture(nil, "OVERLAY", nil, 1)
    arrowGlow:SetSize(ARROW_SIZE * 1.6, ARROW_SIZE * 1.6)
    addon.UIHelpers.SetTextureOr(arrowGlow, ARROW_TEXTURE, ARROW_FALLBACK)
    pcall(arrowGlow.SetBlendMode, arrowGlow, "ADD")
    arrowGlow:SetVertexColor(1, 0.2, 0.1, 0.6)
    local arrow = button:CreateTexture(nil, "OVERLAY", nil, 2)
    arrow:SetSize(ARROW_SIZE, ARROW_SIZE)
    if not addon.UIHelpers.SetTextureOr(arrow, ARROW_TEXTURE, ARROW_FALLBACK) then arrow:SetVertexColor(1, 0.15, 0.1, 1) end
    arrowGlow:SetPoint("CENTER", arrow, "CENTER")
    arrow:Hide(); arrowGlow:Hide()
    button.arrow, button.arrowGlow = arrow, arrowGlow
    -- the words above the arrow; the room for its swing stays free
    local arrowLabel = addon.HelperArrow.CreateLabel(button)
    arrowLabel:SetPoint("BOTTOM", button, "TOP", 0, ARROW_SIZE + 14); arrowLabel:Hide()
    button.arrowLabel = arrowLabel
    button.animationTime = 0
    button:SetScript("OnUpdate", function(self, elapsedSeconds)
        if self.armedAt then
            local elapsed = Api.Clock() - self.armedAt
            Catcher.ShakeIcon(self, Catcher.ShakeAmplitude(AzeCaught.CATCH_WINDOW - elapsed))
            Catcher.ColorRing(self, elapsed)
        end
        if not self.pulsing and not self.hinting then return end
        self.animationTime = self.animationTime + (tonumber(elapsedSeconds) or 0)
        local wave = 0.5 + 0.5 * math.sin(self.animationTime * 6)
        if self.pulsing then
            local glowSize = (self.iconSize or ICON_SIZE) + 10 + 10 * wave
            self.glow:SetSize(glowSize, glowSize)
            self.glow:SetAlpha(0.35 + 0.55 * wave)
        end
        if self.hinting then
            self.arrow:ClearAllPoints()
            self.arrow:SetPoint("BOTTOM", self, "TOP", 0, 4 + 6 * wave)
            self.arrowGlow:SetAlpha(0.3 + 0.6 * wave)
        end
    end)
    local texture = button:CreateTexture(nil, "ARTWORK"); texture:SetAllPoints(); texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    addon.UIHelpers.SetTextureOr(texture, ROPE_ICON, ROPE_FALLBACK)
    round(texture)
    button.texture = texture
    local highlight = button:CreateTexture(nil, "HIGHLIGHT"); highlight:SetAllPoints(); highlight:SetColorTexture(1, 1, 1, 0.25)
    round(highlight)
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", function(self) Catcher.Throw(self.unit) end)
    button:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Text["Throw the rope"])
        if self.notFighting then GameTooltip:AddLine(Text["It is not fighting you: attack it first."], 1, 0.3, 0.3, true) end
        if self.chance and self.armedAt then
            GameTooltip:AddLine(Format(Text["Catch chance now: {percent}%"], { percent = math.floor(self.chance * 100 + 0.5) }),
                AzeCaught.QualityColor(self.quality))
        elseif self.chance then
            GameTooltip:AddLine(Format(Text["Catch chance: {percent}% if it dies within {seconds} s of the throw, less the longer it takes."],
                { percent = math.floor(self.chance * 100 + 0.5), seconds = ("%g"):format(AzeCaught.BestTime()) }),
                AzeCaught.QualityColor(self.quality))
        end
        GameTooltip:AddLine(Format(Text["Kill it within {seconds} seconds for a chance to catch it."], { seconds = AzeCaught.CATCH_WINDOW }), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    Catcher.icons[unit] = button
    return button
end

------------------------------------------------------------------ throw effect: a wind-up on the player, then the lasso on the target

local effect   -- { playerPin, targetPin, failPin } built on first use

-- The effect pins: 1x1 frames (parent UIParent, one anchor each) the effect textures live in.
local function effectPins()
    if not effect then
        local function newPin()
            local pin = CreateFrame("Frame", nil, UIParent)
            pin:SetSize(1, 1); pin:SetFrameStrata("HIGH"); pin:EnableMouse(false)
            return pin
        end
        effect = { playerPin = newPin(), targetPin = newPin(), failPin = newPin() }
    end
    return effect
end

-- Forgets the effect pins, so the next effect builds new ones (the offline suite checks how a fresh pin is anchored).
function Catcher.ResetEffectPins() effect = nil end

-- Puts `pin` on the unit's nameplate with ONE SetPoint (the only thing the client allows, see below); no plate or a
-- refused anchor: above the player ("front"). Returns the mode and why it is not "nameplate".
---@param pin table
---@param unit string|nil
---@param point string
---@param relativePoint string
---@param x number
---@param y number
---@return "nameplate"|"front" mode
---@return string|nil why
local function placeOnPlate(pin, unit, point, relativePoint, x, y)
    local plate = unit and Api.NamePlateFor(unit)
    local why
    if plate then
        local anchored, anchorError = pcall(function()
            pin:ClearAllPoints()
            pin:SetPoint(point, plate, relativePoint, x, y)
        end)
        if anchored then return "nameplate", nil end
        why = tostring(anchorError)
    else
        why = "no nameplate"
    end
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", UIParent, "BOTTOMLEFT", UIParent:GetWidth() / 2, UIParent:GetHeight() * (PLAYER_SCREEN_HEIGHT + FRONT_RISE))
    return "front", why
end

-- Lets go of the plate once the effect is over (a recycled plate then carries nothing of ours).
---@param key string
---@param pin table
local function releaseLater(key, pin)
    addon.Animate.Tween(key, LANDING_LINGER, function() end, function()
        pin:ClearAllPoints(); pin:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end)
end

-- The client does not let an addon know where an enemy is on the screen: its world position is
-- hidden (UnitPosition), range checks are restricted in combat, measuring a nameplate taints the addon ("Can't measure
-- restricted regions") and a line may not end on one ("Not allowed to depend on NamePlate1"). A plain frame with ONE
-- anchor on a nameplate is allowed (the rope icon is placed that way). So the throw is two effects, nothing in between:
--   1. wind-up on the player (screen centre, PLAYER_SCREEN_HEIGHT): a rope ring gathers in, sparks rise, a gold flash;
--   2. ROPE_DELAY later the lasso closes and bursts on the target, in a 1x1 pin frame anchored to its nameplate, so it
--      plays on the real enemy wherever it is. Nothing measures the pin; it lets go of the plate after LANDING_LINGER.
-- No nameplate (plates off, target not on screen) or a refused anchor: the lasso plays above the player ("front").
-- Journaled as `throw.effect` with the mode and the reason.
---@param unit string the target unit
---@return table|nil details what was played (also Catcher.lastEffect)
function Catcher.PlayRopeEffect(unit)
    local ok, problem = pcall(function()
        local pins = effectPins()
        local Animate = addon.Animate
        local playerPin, targetPin = pins.playerPin, pins.targetPin
        playerPin:ClearAllPoints()
        playerPin:SetPoint("CENTER", UIParent, "BOTTOMLEFT", UIParent:GetWidth() / 2, UIParent:GetHeight() * PLAYER_SCREEN_HEIGHT)
        local mode, why = placeOnPlate(targetPin, unit, "TOP", "BOTTOM", 0, -LANDING_DROP)
        -- 1. wind-up on the player: the rope gathers in, sparks rise, a gold ring flashes out
        Animate.Ring("ropeWind", playerPin, playerPin, 110, 26, ROPE_COLOR, ROPE_DELAY)
        Animate.Burst("ropeCast", playerPin, playerPin, 0, 0,
            { count = 14, color = { 1, 0.85, 0.4 }, speed = 120, gravity = -80, size = 11, spread = math.pi * 0.8, duration = 0.6 })
        -- 2. the lasso on the target
        Animate.Tween("ropeThrow", ROPE_DELAY, function() end, function()
            Animate.Ring("ropeFlash", playerPin, playerPin, 20, 90, { 1, 0.85, 0.3 }, 0.3)
            Animate.Ring("ropeLasso", targetPin, targetPin, 80, 18, ROPE_COLOR, 0.3)
            Animate.Burst("ropeHit", targetPin, targetPin, 0, 0,
                { count = 16, color = { 1, 0.8, 0.35 }, speed = 100, gravity = 200, size = 12, duration = 0.7 })
            Animate.Ring("ropeHit", targetPin, targetPin, 10, 70, { 1, 0.85, 0.3 }, 0.45)
            releaseLater("ropeLanding", targetPin)
        end)
        local details = { unit = unit, mode = mode, why = why }
        Catcher.lastEffect = details
        AzeCaught.Journal("DEBUG", "throw.effect", "the throw effect was played", details)
        -- dev build: say at once where it landed (and why not on the target)
        if addon.IS_DEVELOPMENT_BUILD then
            addon.Print(("rope effect: %s%s"):format(mode, why and (" (" .. why .. ")") or ""))
        end
    end)
    if not ok then
        Catcher.lastEffect = { mode = "failed", error = tostring(problem), unit = unit }
        AzeCaught.Journal("WARNING", "throw.effect", "the throw effect failed", { error = tostring(problem) })
    end
    return Catcher.lastEffect
end

-- Why the rope icon of a unit stays hidden, or nil when it shows (the client hides values in instances; the journal
-- says which one was missing).
---@param settings table AzeCaught.IconSettings()
---@param plate table|nil
---@param snapshot UnitSnapshot|nil
---@param weakEnough any
---@return string|nil
function Catcher.IconHiddenReason(settings, plate, snapshot, weakEnough)
    if not settings.shown then return "turned off" end
    if plate == "nameplate" then return "target frame mode" end
    if not snapshot then return "unit unreadable (GUID hidden or no unit)" end
    if not snapshot.npc then return "not an NPC" end
    if snapshot.hostile == false then return "not hostile" end
    if snapshot.dead == true or snapshot.health == 0 then return "dead" end
    if AzeCaught.Tried(snapshot.guid) then return "already tried" end
    if not weakEnough then
        return snapshot.health == nil and "health hidden and not the target" or "health above the threshold"
    end
    if not plate or plate == "nameplate" then return "no nameplate frame" end
    return nil
end

-- The target frame when the icons go there (settings.atTarget and this client has one), else nil. Without a target
-- frame the icons stay on the nameplates (journaled once).
---@param settings table AzeCaught.IconSettings()
---@return table|nil
function Catcher.AtTarget(settings)
    if not settings.atTarget then return nil end
    local frame = Api.TargetFrameAnchor()
    if not frame and not Catcher.noTargetFrameNoted then
        Catcher.noTargetFrameNoted = true
        AzeCaught.Journal("WARNING", "icon.anchor", "no target frame on this client: the icons stay on the nameplates")
    end
    return frame
end

-- Journals the icon state of a unit when its reason changes (DEBUG; "health above the threshold" is the normal case
-- and not written). Bounded by the 40 nameplate tokens.
---@param unit string
---@param snapshot UnitSnapshot|nil
---@param reason string|nil
function Catcher.NoteIconReason(unit, snapshot, reason)
    Catcher.iconReasons = Catcher.iconReasons or {}
    local key = (snapshot and snapshot.guid or "?") .. "|" .. tostring(reason)
    if Catcher.iconReasons[unit] == key then return end
    Catcher.iconReasons[unit] = key
    if reason == "health above the threshold" then return end
    AzeCaught.Journal("DEBUG", "icon.state", reason and "the rope icon stays hidden" or "the rope icon is shown",
        { unit = unit, reason = reason, npc = snapshot and snapshot.npc, health = snapshot and (snapshot.health and
            ("%.0f%%"):format(snapshot.health * 100) or "hidden"), instance = Api.InInstance() })
end

-- Shows or hides the rope icon of one nameplate unit.
---@param unit string
function Catcher.UpdateIcon(unit)
    local button = Catcher.icons[unit]
    local snapshot = Api.UnitSnapshot(unit)
    local settings = AzeCaught.IconSettings()
    local targetFrame = Catcher.AtTarget(settings)
    -- target frame mode: only the "target" unit has an icon (at the target frame); nameplate units have none
    if unit == "target" and not targetFrame then
        -- nameplate mode: the target's icon is its nameplate unit's
        if button then button:Hide() end
        Catcher.UpdateCatchItems(unit)
        return
    end
    local plate
    if targetFrame then plate = unit == "target" and targetFrame or "nameplate"
    else plate = Api.NamePlateFor(unit) end
    -- health hidden (a secret in combat): the icon shows on the current target, and the throw rolls at the threshold
    local weakEnough = snapshot and ((snapshot.health and snapshot.health <= AzeCaught.THROW_HEALTH)
        or (snapshot.health == nil and Api.UnitGuid("target") == snapshot.guid))
    local hiddenBecause = Catcher.IconHiddenReason(settings, plate, snapshot, weakEnough)
    Catcher.NoteIconReason(unit, snapshot, hiddenBecause)
    if hiddenBecause then
        if button then button:Hide() end
        Catcher.UpdateCatchItems(unit)
        return
    end
    button = iconFor(unit)
    button.unit = unit
    local ok, problem = pcall(function()
        button:ClearAllPoints()
        if targetFrame then
            -- right of the target frame's portrait, moved by the icon settings
            button:SetPoint("LEFT", plate, "RIGHT", settings.x, settings.y)
        else
            -- above the plate (the level and name stay readable), moved by the icon settings
            button:SetPoint("BOTTOM", plate, "TOP", settings.x, settings.y)
        end
        button:SetSize(settings.size, settings.size)
        button.iconSize = settings.size   -- never measured: the button hangs on a nameplate
    end)
    if not ok then
        Catcher.anchorFailures = Catcher.anchorFailures + 1
        if Catcher.anchorFailures == 1 then
            AzeCaught.Journal("WARNING", "icon.anchor", "the rope icon could not be attached to a nameplate", { error = tostring(problem) })
        end
        button:Hide()
        return
    end
    Catcher.StyleIcon(button, snapshot)
    button:Show()
    Catcher.UpdateCatchItems(unit)
end

-- The catch items (UI/CatchItems.lua) follow the target's icon: updated when the target's unit changes.
---@param unit string
function Catcher.UpdateCatchItems(unit)
    local guid = Api.UnitGuid("target")
    if unit == "target" or (guid and Api.UnitGuid(unit) == guid) then addon.CatchItems.Update() end
end

-- The ring of an armed icon in the colour of the chance for a death `elapsed` seconds after the throw; keeps
-- button.quality and button.chance for the tooltip.
---@param button table
---@param elapsed number
function Catcher.ColorRing(button, elapsed)
    local quality = AzeCaught.ThrowQuality(elapsed, button.classification)
    button.quality = quality
    button.chance = AzeCaught.Chance(elapsed, button.classification).chance
    local red, green, blue = AzeCaught.QualityColor(quality)
    button.border:SetColorTexture(red, green, blue, 1)
    return red, green, blue
end

-- The ring (plain before the throw, then the colour of the falling chance while the rope is out), the glow (armed:
-- gold) and the first-throw arrow of one icon.
---@param button table
---@param snapshot UnitSnapshot
function Catcher.StyleIcon(button, snapshot)
    local throw = AzeCaught.throws[snapshot.guid]
    local armed = throw ~= nil
    -- catch mode: the net icon and the shake clock (OnUpdate); back to the rope and still otherwise
    button.armedAt = throw and throw.at or nil
    local iconPath = armed and CATCH_ICON or ROPE_ICON
    if button.iconPath ~= iconPath then
        button.iconPath = iconPath
        addon.UIHelpers.SetTextureOr(button.texture, iconPath, armed and ROPE_ICON or ROPE_FALLBACK)
    end
    if not armed then Catcher.ShakeIcon(button, 0) end
    -- not fighting me (yet): greyed out; a click explains the refusal
    button.notFighting = snapshot.fighting == false and not armed
    pcall(button.texture.SetDesaturated, button.texture, button.notFighting)
    button:SetAlpha(button.notFighting and 0.5 or 1)
    button.classification = snapshot.classification
    if armed then
        Catcher.ColorRing(button, Api.Clock() - throw.at)
    else
        -- plain until the throw: the colour means "the clock runs"; the tooltip names the best chance
        button.quality, button.chance = nil, AzeCaught.Chance(0, snapshot.classification).chance
        button.border:SetColorTexture(0.05, 0.05, 0.05, 0.9)
    end
    button.pulsing = false
    if armed then
        local glowSize = (button.iconSize or ICON_SIZE) + 12
        button.glow:SetSize(glowSize, glowSize); button.glow:SetVertexColor(1, 0.82, 0.2, 1); button.glow:SetAlpha(0.8)
        button.glow:Show()
    else
        button.glow:Hide()
    end
    local hinting = (Catcher.forceHint or AzeCaught.NeedsThrowHint()) and not armed
    button.hinting = hinting
    button.arrow:SetShown(hinting); button.arrowGlow:SetShown(hinting)
    button.arrowLabel:SetShown(hinting)
    if hinting then
        button.arrowLabel:SetLabel(Text["Weaken it, then click the rope to catch it."])
        button.arrow:ClearAllPoints(); button.arrow:SetPoint("BOTTOM", button, "TOP", 0, 4)
        if not Catcher.hintPrinted then
            Catcher.hintPrinted = true
            addon.Print(Format(Text["New: click the rope icon above a weakened enemy, then finish it within {seconds} seconds to catch it."],
                { seconds = AzeCaught.CATCH_WINDOW }))
            AzeCaught.Journal("INFORMATION", "hint.arrow", "the first-throw arrow was shown", { forced = Catcher.forceHint or nil })
        end
    end
end

function Catcher.RefreshIcons()
    for unit in pairs(Catcher.icons) do Catcher.UpdateIcon(unit) end
    for _, unit in pairs(Catcher.unitByGuid) do Catcher.UpdateIcon(unit) end
    Catcher.UpdateIcon("target")
end

-- The rope icon of the current target when it is shown (its nameplate unit's, or the target frame's), else nil.
---@return table|nil
function Catcher.TargetIcon()
    local guid = Api.UnitGuid("target")
    if not guid then return nil end
    local candidates = { Catcher.icons.target, Catcher.icons[Catcher.unitByGuid[guid] or ""] }
    for _, button in pairs(candidates) do
        if button and button:IsShown() and button.unit and Api.UnitGuid(button.unit) == guid then return button end
    end
    return nil
end

-- The rope failed (two different effects):
--   "escape": the NPC died and slipped out: red rope fragments fly off the target and a grey puff spreads;
--   "snap":   killed too slow: the rope icon cracks into brown and grey shards where it was.
-- Both play in a pin on the unit's nameplate (one anchor, like the throw), else above the player. Journaled as
-- `fail.effect`; a short snap sound.
---@param kind "escape"|"snap"
---@param unit string|nil
---@return table details (also Catcher.lastFailEffect)
function Catcher.PlayFailEffect(kind, unit)
    local ok, problem = pcall(function()
        local pin = effectPins().failPin
        local Animate = addon.Animate
        local mode, why
        if kind == "snap" then
            local settings = AzeCaught.IconSettings()
            mode, why = placeOnPlate(pin, unit, "CENTER", "TOP", settings.x, settings.y + settings.size / 2)
            Animate.Burst("failShards", pin, pin, 0, 0,
                { count = 14, color = ROPE_COLOR, speed = 110, gravity = 260, size = 9, duration = 0.7 })
            Animate.Burst("failDust", pin, pin, 0, 0,
                { count = 8, color = { 0.6, 0.6, 0.6 }, speed = 60, gravity = 40, size = 12, duration = 0.6 })
            Animate.Ring("failRing", pin, pin, settings.size + 6, settings.size * 2.4, { 0.55, 0.5, 0.45 }, 0.4)
        else
            mode, why = placeOnPlate(pin, unit, "TOP", "BOTTOM", 0, -LANDING_DROP)
            Animate.Burst("failShards", pin, pin, 0, 0,
                { count = 18, color = { 0.9, 0.2, 0.12 }, speed = 150, gravity = 160, size = 11, duration = 0.8 })
            Animate.Burst("failDust", pin, pin, 0, 0,
                { count = 10, color = { 0.75, 0.72, 0.68 }, speed = 50, gravity = -30, size = 16, duration = 0.9 })
            Animate.Ring("failRing", pin, pin, 20, 90, { 0.95, 0.25, 0.15 }, 0.45)
        end
        releaseLater("failLanding", pin)
        Api.PlaySoundNamed(SNAP_SOUNDS)
        Catcher.lastFailEffect = { kind = kind, unit = unit, mode = mode, why = why }
        AzeCaught.Journal("DEBUG", "fail.effect", "the rope fail effect was played", Catcher.lastFailEffect)
    end)
    if not ok then
        Catcher.lastFailEffect = { kind = kind, mode = "failed", error = tostring(problem), unit = unit }
        AzeCaught.Journal("WARNING", "fail.effect", "the rope fail effect failed", { error = tostring(problem) })
    end
    return Catcher.lastFailEffect
end

------------------------------------------------------------------ active time, publishing, reminders, payout

---@param need string
---@return string
local function needText(need)
    if need == "hunger" then return Text["{name} is hungry."] end
    if need == "thirst" then return Text["{name} is thirsty."] end
    if need == "affection" then return Text["{name} wants to be petted."] end
    return Text["{name} is tired."]
end

local function remind(companion)
    Catcher.lastZones[companion.uid] = Catcher.lastZones[companion.uid] or {}
    local lastZones = Catcher.lastZones[companion.uid]
    for _, need in ipairs(AzeCaught.NEEDS) do
        local zone = companion.zones[need]
        local previous = lastZones[need]
        local worse = (zone == "needy" and previous == "ok") or ((zone == "critical" or zone == "empty") and previous ~= "critical" and previous ~= "empty")
        if worse and previous ~= nil and AzeCaught.Settings().notify then
            addon.Print(Format(needText(need), { name = addon.Utility.ChatSafe(AzeCaught.ShownName(companion)) })
                .. (zone ~= "needy" and (" |cffff4040" .. Text["(critical)"] .. "|r") or ""))
        end
        lastZones[need] = zone
    end
end

-- Writes my companion into my game record when something changed (at most every PUBLISH_MINIMUM_GAP) or every
-- PUBLISH_EVERY seconds. `force` publishes now (select, care, death).
---@param force? boolean
function Catcher.PublishSoon(force)
    local clock = Api.Clock()
    Catcher.dirty = true
    if not force and clock - Catcher.lastPublish < PUBLISH_MINIMUM_GAP then return end
    Catcher.dirty = false
    Catcher.lastPublish = clock
    if AzeCaught.Publish(me(), now()) then addon.Events.Fire("GAMES_CHANGED") end
end

------------------------------------------------------------------ companion arena

local ARENA_TICK = 5   -- seconds between arena checks (training, answers, fights, bets)
Catcher.lastArena = 0

-- Writes my arena section into my game record (a new rev) and announces it; redraws the panel.
function Catcher.PublishArena()
    if addon.Games.SetSection(me(), "arena", addon.Arena.BuildSection(), now()) then addon.Events.Fire("GAMES_CHANGED") end
    addon.Events.Fire("CAUGHT_CHANGED")
end

local STAT_TEXT = { atk = Text["Attack"], def = Text["Defense"], spd = Text["Speed"], vit = Text["Vitality"] }
Catcher.ARENA_STAT_TEXT = STAT_TEXT

-- One chat line per arena notice (Arena.Settle).
---@param notice table
---@return string|nil
function Catcher.ArenaNoticeText(notice)
    local function short(name) return addon.Utility.ChatSafe((name or "?"):match("^([^%-]+)") or name or "?") end
    if notice.kind == "challenged" then
        return Format(Text["{name} challenges your companion to an arena fight (wager {gold}). Answer in AzeCaught > Arena."],
            { name = short(notice.from), gold = money(notice.wager) })
    elseif notice.kind == "answered" then
        return Format(notice.accepted and Text["{name} accepted your arena challenge. The fight is decided in 5 minutes."]
            or Text["{name} declined your arena challenge."], { name = short(notice.by) })
    elseif notice.kind == "ready" then
        return "|cffffd100" .. Format(Text["Arena: your fight against {name} is decided. Watch it in AzeCaught > Arena to see the result."],
            { name = short(notice.opponent) }) .. "|r"
    elseif notice.kind == "betready" then
        return Format(Text["Arena: the fight you bet on ({name}) is decided. Watch it to see your bet's result."], { name = short(notice.fighter) })
    elseif notice.kind == "countered" then
        return "|cffffd100" .. Format(Text["{name} made a counter offer to your arena challenge: {gold} instead of {offered}. Answer in AzeCaught > Arena."],
            { name = short(notice.by), gold = money(notice.wager), offered = money(notice.offered) }) .. "|r"
    elseif notice.kind == "counteranswered" then
        return Format(notice.accepted and Text["{name} accepted your counter offer ({gold}). The fight is decided in 5 minutes."]
            or Text["{name} declined your counter offer."], { name = short(notice.by), gold = money(notice.wager) })
    elseif notice.kind == "won" then
        return "|cff66ff66" .. Format(Text["Arena: your companion beat {name}! (+{gold})"], { name = short(notice.opponent), gold = money(notice.payout or notice.wager * 2) }) .. "|r"
    elseif notice.kind == "lost" then
        return "|cffff6060" .. Format(Text["Arena: {name} beat your companion."], { name = short(notice.opponent) }) .. "|r"
    elseif notice.kind == "refund" and notice.why == "matched" then
        return Format(Text["Arena: you and {name} both stake the lower wager, {stake}; {gold} came back to your pool."],
            { name = short(notice.opponent), stake = money(notice.stake), gold = money(notice.wager) })
    elseif notice.kind == "refund" then
        return notice.wager > 0 and Format(Text["Arena: {gold} came back to your pool."], { gold = money(notice.wager) }) or nil
    elseif notice.kind == "betwon" then
        return "|cff66ff66" .. Format(Text["Arena bet won: {gold} on {name}."], { gold = money(notice.payout), name = short(notice.fighter) }) .. "|r"
    elseif notice.kind == "betlost" then
        return Format(Text["Arena bet lost: {name} did not win."], { name = short(notice.fighter) })
    end
    return nil
end

-- Training, answers, fights and bets: runs every ARENA_TICK seconds from the tick (and on demand).
---@param force? boolean
function Catcher.ArenaTick(force)
    local clock = Api.Clock()
    if not force and clock - Catcher.lastArena < ARENA_TICK then return end
    Catcher.lastArena = clock
    local Arena = addon.Arena
    local publish = false
    local finished = Arena.FinishTrainings()
    for _, done in ipairs(finished) do
        addon.Print(Format(Text["Training done: {name}'s {stat} is now {points}."], { name = addon.Utility.ChatSafe(AzeCaught.ShownName(AzeCaught.Companion(done.uid))),
            stat = STAT_TEXT[done.stat], points = done.points }))
    end
    if #finished > 0 then
        Api.PlaySound(Api.SoundKitFor({ "LEVELUPSOUND", "IG_QUEST_LIST_COMPLETE" }))
        addon.Events.Fire("CAUGHT_CHANGED")
    end
    -- the dev dummy and the sparring member (dev build only) accept my challenges to them
    for _, responder in ipairs(addon.IS_DEVELOPMENT_BUILD and Arena.DevResponders(addon.Games.simulated) or {}) do
        if Arena.DummyRespond(responder, me(), now()) > 0 then
            addon.Print("[dev] " .. responder.name .. " accepted your challenge: the fight is decided in " .. math.floor(Arena.BET_WINDOW / 60) .. " minutes")
            addon.Events.Fire("CAUGHT_CHANGED")
        end
    end
    local notices, changed = Arena.Settle(addon.Games.AllRecords(), me(), now())
    for _, notice in ipairs(notices) do
        local line = Catcher.ArenaNoticeText(notice)
        if line then addon.Print(line) end
        if notice.kind == "challenged" or notice.kind == "countered" then Api.PlaySound(Api.SoundKitFor({ "READY_CHECK", "RAID_WARNING" })) end
        if notice.kind == "won" or notice.kind == "lost" or notice.kind == "refund" or notice.kind == "betwon" then publish = true end
        if notice.kind == "won" or notice.kind == "lost" or notice.kind == "ready" then Catcher.lastFight = notice.id end
    end
    if changed or publish then Catcher.PublishArena()
    elseif #notices > 0 then addon.Events.Fire("CAUGHT_CHANGED") end
end

-- Settles the ended periods of the guild boards (Boards.Payout) and prints each podium place. Returns the total paid.
---@return integer
function Catcher.RunPayout()
    local total = 0
    for _, payment in ipairs(addon.Boards.Payout(me(), addon.Games.StoredRecords(), now())) do
        if payment.amount > 0 then
            total = total + payment.amount
            local board = Text[addon.Boards.BY_ID[payment.board].name]
            local line = payment.kind == "day" and Text["Daily guild board {board}: place {rank}, {gold} added to your pool."]
                or Text["Weekly guild board {board}: place {rank}, {gold} added to your pool."]
            addon.Print("|cff66ff66" .. Format(line, { board = board, rank = payment.rank, gold = money(payment.amount) }) .. "|r")
        end
    end
    if total > 0 then addon.Events.Fire("CAUGHT_CHANGED") end
    return total
end

function Catcher.OnTick()
    local clock = Api.Clock()
    local elapsedSeconds = Catcher.lastClock and (clock - Catcher.lastClock) or 0
    Catcher.lastClock = clock
    local serverNow = now()
    local result = AzeCaught.Tick(elapsedSeconds, serverNow, addon.Duels.Busy())
    AzeCaught.ExpireThrows(clock)
    for guid, stored in pairs(Catcher.dumps) do
        if clock - stored.at > 60 then Catcher.dumps[guid] = nil end
    end
    for _, dead in ipairs(result.dead or {}) do
        addon.Print("|cffff4040" .. Format(Text["{name} died: it was left hungry or thirsty for too long."],
            { name = addon.Utility.ChatSafe(AzeCaught.ShownName(dead)) }) .. "|r")
        Catcher.lastZones[dead.uid] = nil
    end
    for _, slept in ipairs(result.autoSlept or {}) do
        addon.Print(Format(Text["{name} lies down on the Sleeping Bed."], { name = addon.Utility.ChatSafe(AzeCaught.ShownName(slept)) }))
        addon.Log.Protected("caught.autosleep", "showing the auto sleep failed", addon.AzeCaughtPanel.AutoSlept, slept)
    end
    for _, cared in ipairs(result.autoCared or {}) do
        addon.Print(Format(Text["{name} used {item}."], { name = addon.Utility.ChatSafe(AzeCaught.ShownName(cared.companion)), item = cared.item.name }))
        addon.Log.Protected("caught.autocare", "showing the auto care failed", addon.AzeCaughtPanel.AutoCared, cared.companion, cared.item)
    end
    local living = AzeCaught.ActiveList()
    if result.died then
        Catcher.PublishSoon(true)
    elseif #living > 0 then
        for _, companion in ipairs(living) do remind(companion) end
        if result.changed then Catcher.PublishSoon(false) end
        if Catcher.dirty and clock - Catcher.lastPublish >= PUBLISH_MINIMUM_GAP then Catcher.PublishSoon(true) end
        if clock - Catcher.lastPublish >= PUBLISH_EVERY then Catcher.PublishSoon(true) end
    end
    if result.changed or result.died then addon.Events.Fire("CAUGHT_CHANGED") end
    addon.Log.Protected("caught.arena", "the arena check failed", Catcher.ArenaTick)
    if clock - (Catcher.lastFill or -math.huge) >= 10 then
        Catcher.lastFill = clock
        addon.Log.Protected("caught.display", "giving companions a look failed", Catcher.FillDisplays)
    end
    -- the guild boards: every minute (a period is paid PAY_DELAY after it ended, once)
    if Catcher.payoutReady and clock - (Catcher.lastPayout or -math.huge) >= 60 then
        Catcher.lastPayout = clock
        addon.Log.Protected("caught.payout", "the guild board payout failed", Catcher.RunPayout)
    end
end

-- Starts the ticker and the payout check (PLAYER_LOGIN).
function Catcher.Start()
    if Catcher.started then return end
    Catcher.started = true
    Catcher.lastClock = Api.Clock()
    for _, companion in ipairs(AzeCaught.ActiveList()) do
        Catcher.lastZones[companion.uid] = {}
        for _, need in ipairs(AzeCaught.NEEDS) do Catcher.lastZones[companion.uid][need] = companion.zones[need] end
    end
    if C_Timer then
        Catcher.ticker = C_Timer.NewTicker(1, function()
            addon.Log.Protected("caught.tick", "the AzeCaught tick failed", Catcher.OnTick)
        end)
        C_Timer.After(5, function()
            addon.Log.Protected("caught.publish", "publishing failed", Catcher.PublishSoon, true)
            -- my arena section carries my version: write it when it is missing or from an older build
            addon.Log.Protected("caught.arenaversion", "publishing the arena version failed", function()
                if addon.Arena.SectionStale(addon.Games.Mine(me())) then Catcher.PublishArena() end
            end)
        end)
        -- after the first records arrived: the ended board periods (the stored records of the last session count too)
        C_Timer.After(60, function() Catcher.payoutReady = true end)
    end
    addon.Wallet.NormalizeCoins(me(), now())
    AzeCaught.Journal("INFORMATION", "start", "AzeCaught started",
        { found = addon.Utility.Count(AzeCaught.State().collection), active = #AzeCaught.State().activeIDs,
          activeSeconds = math.floor(AzeCaught.State().activeSeconds), balance = addon.Wallet.Balance(me()),
          version = addon.VERSION })
end

------------------------------------------------------------------ game events

local eventFrame = CreateFrame("Frame")
local onEvent = {}

function onEvent.NAME_PLATE_UNIT_ADDED(unit)
    local guid = Api.UnitGuid(unit)
    if guid then Catcher.unitByGuid[guid] = unit end
    Catcher.UpdateIcon(unit)
end

function onEvent.NAME_PLATE_UNIT_REMOVED(unit)
    Catcher.CheckKill(unit)   -- a dead enemy's plate goes away; the unit is still readable here
    for guid, plateUnit in pairs(Catcher.unitByGuid) do
        if plateUnit == unit then Catcher.unitByGuid[guid] = nil end
    end
    if Catcher.icons[unit] then Catcher.icons[unit]:Hide() end
end

-- units the player can see; the rest of a raid's health events are not looked at
---@param unit any
---@return boolean
local function watchedUnit(unit)
    return type(unit) == "string" and (unit == "target" or unit == "softenemy" or unit == "mouseover" or unit == "focus"
        or unit:find("^nameplate") ~= nil)
end

function onEvent.UNIT_HEALTH(unit)
    if not watchedUnit(unit) then return end
    if unit:find("^nameplate") or unit == "target" then Catcher.UpdateIcon(unit) end
    if next(AzeCaught.throws) then Catcher.CheckDeath(unit) end
    if next(Catcher.fought) then Catcher.CheckKill(unit) end
end

function onEvent.UNIT_THREAT_LIST_UPDATE(unit)
    if not watchedUnit(unit) then return end
    Catcher.NoteIfFighting(unit)
    if unit:find("^nameplate") or unit == "target" then Catcher.UpdateIcon(unit) end   -- greyed until it fights me
end

function onEvent.PLAYER_TARGET_CHANGED()
    if Api.UnitGuid("target") then Catcher.NoteIfFighting("target") end
    Catcher.RefreshIcons()   -- with hidden health the icon follows the target
end

-- the dungeon probe shows the last boss encounter (its id and name may identify a boss whose GUID is hidden)
if addon.IS_DEVELOPMENT_BUILD then
    function onEvent.ENCOUNTER_START(encounterID, encounterName)
        local id, name = Api.NotSecret(encounterID), Api.NotSecret(encounterName)
        Catcher.lastEncounter = { id = id ~= nil and id or "secret", name = name ~= nil and name or "secret" }
    end
end

for gameEvent in pairs(onEvent) do
    local ok = pcall(eventFrame.RegisterEvent, eventFrame, gameEvent)
    if not ok then AzeCaught.Journal("WARNING", "events.register", "this client does not know a game event", { event = gameEvent }) end
end
eventFrame:SetScript("OnEvent", function(_, gameEvent, ...)
    local handler = onEvent[gameEvent]
    if handler then addon.Log.Protected("caught.event", "an AzeCaught event handler failed (" .. tostring(gameEvent) .. ")", handler, ...) end
end)

------------------------------------------------------------------ slash commands (diagnostics in English on purpose)

---@param details table
---@return string
local function keyValues(details)
    local parts = {}
    for _, key in ipairs(addon.Utility.SortedKeys(details)) do parts[#parts + 1] = key .. "=" .. tostring(details[key]) end
    return table.concat(parts, " ")
end

local function printLine(text) print(addon.Utility.Escape(text)) end

---@type table<string, fun(arguments: string)>
local commands = {}
Catcher.commands = commands

function commands.state()
    local caught = AzeCaught.State()
    local companion = AzeCaught.Shown()
    printLine(("active companions %d/%d: %s"):format(#caught.activeIDs, AzeCaught.MAXIMUM_ACTIVE, table.concat(caught.activeIDs, ", ")))
    printLine(("AzeCaught: active time %ds, found %d, notify %s, verbose %s, paidWeek %s, firstCatchDone %s"):format(
        math.floor(caught.activeSeconds), addon.Utility.Count(caught.collection), tostring(AzeCaught.Settings().notify),
        tostring(AzeCaught.Settings().verbose == true), tostring(caught.paidWeek), tostring(caught.firstCatchDone == true)))
    if not companion then printLine("no companion") return end
    printLine(keyValues(AzeCaught.Describe(companion)))
    for _, need in ipairs(AzeCaught.NEEDS) do
        local seconds = AzeCaught.SecondsUntilNeedy(companion, need)
        printLine(("  %s %.1f zone=%s needyIn=%s"):format(need, companion[need], companion.zones[need],
            seconds == math.huge and "asleep" or (math.floor(seconds / 60) .. "min")))
    end
end

function commands.log(arguments)
    local count = tonumber((arguments or ""):match("^(%d+)")) or 20
    local filter = (arguments or ""):gsub("^%d+%s*", "")
    local lines = AzeCaught.JournalLines(count, filter ~= "" and filter or nil)
    if #lines == 0 then printLine("journal: no lines" .. (filter ~= "" and (" matching '" .. filter .. "'") or "")) end
    for _, line in ipairs(lines) do printLine(line) end
end

function commands.wallet()
    local breakdown = addon.Wallet.Breakdown(me())
    printLine(("balance %d = grant %d + casino %d (coin %d, slots %d, survivor %d, survivor before 1.9 %d) - pending %d + earned %d - spent %d (base units, 10000 = 1 AzeCoin)"):format(
        breakdown.balance, breakdown.grant, breakdown.casino, breakdown.byGame.coin, breakdown.byGame.slots, breakdown.byGame.survivor,
        breakdown.byGame.legacySurvivor, breakdown.pending, breakdown.earned, breakdown.spent))
    local now = addon.Utility.Now()
    for _, game in ipairs(addon.Model.CAPPED_GAMES) do
        printLine(("daily win limit %s: paid net today %d, left %d of %d (base units)"):format(game.key,
            addon.Wallet.CasinoDay(now).n[game.key] or 0, addon.Wallet.WinRemaining(now, game.key), addon.Wallet.Cap(game.key)))
    end
    local entries = addon.Wallet.Ledger().entries
    for index = math.max(1, #entries - 9), #entries do
        local entry = entries[index]
        printLine(("  %s %s %+d -> %d %s"):format(date and date("%m-%d %H:%M", entry.t) or entry.t, entry.k, entry.a, entry.b, entry.note or ""))
    end
end

function commands.chance()
    local snapshot = Api.UnitSnapshot("target")
    if not snapshot or not snapshot.npc then printLine("chance: target an NPC") return end
    local throw = AzeCaught.throws[snapshot.guid]
    local elapsed = throw and (Api.Clock() - throw.at) or 0
    local breakdown = AzeCaught.Chance(elapsed, snapshot.classification)
    local healthKnown = type(snapshot.health) == "number"
    printLine(("chance %.1f%% = time %.1f%% (%.1f s %s, best within %.1f s) - rarity %.1f (%s), at least %.0f%%%s; at the window's end %.1f%%; hp %s; icon %s; reward %s; rolled %s"):format(
        breakdown.chance * 100, breakdown.timeChance * 100, elapsed, throw and "since the throw" or "not thrown", AzeCaught.BestTime(),
        breakdown.malus * 100, breakdown.classification, AzeCaught.MINIMUM_CHANCE * 100, breakdown.best and " (best)" or "",
        AzeCaught.Chance(AzeCaught.CATCH_WINDOW, snapshot.classification).chance * 100,
        healthKnown and ("%.1f%%"):format(snapshot.health * 100) or "hidden",
        (not healthKnown or snapshot.health <= AzeCaught.THROW_HEALTH) and "yes" or "no", money(AzeCaught.Reward(breakdown.chance)),
        tostring(AzeCaught.rolled[snapshot.guid] ~= nil)))
end

function commands.collection()
    local caughtCount, newest = 0, {}
    for npcID, entry in pairs(AzeCaught.State().collection) do
        if entry.caught > 0 then caughtCount = caughtCount + 1 end
        newest[#newest + 1] = { npc = npcID, entry = entry }
    end
    table.sort(newest, function(left, right) return left.entry.seen > right.entry.seen end)
    printLine(("collection: %d found, %d caught"):format(#newest, caughtCount))
    for index = 1, math.min(5, #newest) do
        local item = newest[index]
        printLine(("  %d %s lvl %d %s display %d caught %d"):format(item.npc, item.entry.n, item.entry.lvl, item.entry.cls, item.entry.disp, item.entry.caught))
    end
end

local function toggle(field, arguments)
    local word = (arguments or ""):match("^%s*(%S*)")
    local settings = AzeCaught.Settings()
    if word == "on" then settings[field] = true elseif word == "off" then settings[field] = field == "notify" and false or nil end
    printLine(field .. " " .. ((settings[field] and "on") or "off"))
    addon.Events.Fire("CAUGHT_CHANGED")
end
function commands.verbose(arguments) toggle("verbose", arguments) end
function commands.notify(arguments) toggle("notify", arguments) end

function commands.export()
    local line = AzeCaught.Export(me())
    AzeCaught.State().lastExport = line
    printLine(line)
    printLine("(also saved as lastExport in the SavedVariables file after /reload or logout)")
end

-- /gg caught dump [unit]: everything the client tells about a unit (default target), into the journal and chat
function commands.dump(arguments)
    local unit = ((arguments or ""):match("^%s*(%S+)") or "target"):lower()
    local values = Api.UnitDump(unit)
    AzeCaught.Journal("INFORMATION", "dump", "everything the client tells about a unit", values)
    for _, key in ipairs(addon.Utility.SortedKeys(values)) do printLine(("  %s = %s"):format(key, values[key])) end
end

-- /gg caught identity [unit]: every other way the client might say who a unit is (dungeons hide the GUID and name)
function commands.identity(arguments)
    local unit = ((arguments or ""):match("^%s*(%S+)") or "target"):lower()
    local values = Api.IdentityProbe(unit)
    AzeCaught.Journal("INFORMATION", "identity", "other ways to tell who a unit is", values)
    for _, key in ipairs(addon.Utility.SortedKeys(values)) do printLine(("  %s = %s"):format(key, values[key])) end
end

-- /gg caught model: what the game models can do here (the runner's animations, the camera for the Survivor top view).
-- Shows the companion from above in the middle of the screen for 15 s (screenshot it); results go to chat and journal.
local probeView   -- the model view of /gg caught model (made once, shown again on every call)
local probeShownCount = 0   -- only the latest call's timer hides it
function commands.model()
    local companion = AzeCaught.Active()
    if not companion then printLine("model: no companion") return end
    if not probeView then
        local frame = CreateFrame("Frame", nil, UIParent)
        frame:SetSize(160, 160); frame:SetPoint("CENTER", UIParent, "CENTER", 0, 80); frame:SetFrameStrata("DIALOG")
        local plate = frame:CreateTexture(nil, "BACKGROUND"); plate:SetAllPoints(); plate:SetColorTexture(0, 0, 0, 0.6)
        probeView = addon.ModelView.New(frame, { width = 160, height = 160, area = "probe" })
        probeView.frame:SetAllPoints()
    end
    local view, frame = probeView, probeView.frame:GetParent()
    frame:Show()
    view.Forget()
    local loaded = view.Show(companion)
    local methods = view.Capabilities()
    local camera = view.LookFrom({ 0.01, 0, 4 }, { 0, 0, 0 })
    local animations = {}
    for _, animationID in ipairs({ 0, 1, 4, 5, 9, 16, 17, 26, 37, 38, 39, 40 }) do
        local has = view.Has(animationID)
        if has == nil then break end   -- the client cannot tell
        animations[#animations + 1] = animationID .. "=" .. tostring(has)
    end
    local line = ("model: loaded %s, top camera %s | %s | animations %s"):format(tostring(loaded), tostring(camera),
        table.concat(methods, " "), #animations > 0 and table.concat(animations, " ") or "unknown")
    printLine(line)
    AzeCaught.Journal("INFORMATION", "probe.model", "model capabilities", { line = line })
    probeShownCount = probeShownCount + 1
    local shownCount = probeShownCount
    if C_Timer then C_Timer.After(15, function() if probeShownCount == shownCount then frame:Hide() end end) end
end

-- What this client can do: S1 display capture, S2 model animations, S3 nameplate icons (results also go to the journal).
function commands.probe()
    local targetSnapshot = Api.UnitSnapshot("target")
    local display = targetSnapshot and targetSnapshot.npc and Catcher.CaptureDisplay("target")
    local result1 = targetSnapshot and targetSnapshot.npc and ("display " .. tostring(display)) or "target an NPC first"
    local companionView = addon.AzeCaughtPanel.widgets.modelView
    local animations = {}
    if companionView then
        for _, animationID in ipairs({ 0, 4, 5, 26, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 100, 101, 102, 103, 113, 114 }) do
            if companionView.Has(animationID) == true then animations[#animations + 1] = animationID end
        end
    end
    local result2 = companionView and ("animations " .. (#animations > 0 and table.concat(animations, ",") or "none or HasAnimation missing"))
        or "open the AzeCaught companion view first"
    local plates = 0
    for _ in pairs(Catcher.unitByGuid) do plates = plates + 1 end
    local result3 = ("nameplates %d, icons shown %d, anchor failures %d, combat %s"):format(plates,
        (function() local shown = 0 for _, button in pairs(Catcher.icons) do if button:IsShown() then shown = shown + 1 end end return shown end)(),
        Catcher.anchorFailures, tostring(InCombatLockdown and InCombatLockdown() or false))
    printLine("S1 " .. result1); printLine("S2 " .. result2); printLine("S3 " .. result3)
    AzeCaught.Journal("INFORMATION", "probe", "spike probe", { s1 = result1, s2 = result2, s3 = result3 })
end

-- dev build only: cheats for testing without hours of play
local developmentCommands = {}

-- /ggd caught restore <code>: brings back a lost companion from a restore code built out of a backup (support tests)
function developmentCommands.restore(arguments)
    local companion, refusal = AzeCaught.Restore(arguments, now())
    if not companion then
        printLine(({ used = "restore: this character already used a restore code",
            readonly = "restore: this session runs without saving", rosterfull = "restore: the roster is full" })[refusal]
            or "restore: the code is not valid (copy it exactly)")
        return
    end
    local progress = addon.Arena.Progress(companion)
    printLine(("restore: %s is back and active (hearts %d, arena XP %d, training atk %d def %d spd %d vit %d)"):format(
        companion.n, companion.hearts, progress.xp, progress.tr.atk, progress.tr.def, progress.tr.spd, progress.tr.vit))
    addon.Catcher.lastZones = {}
    addon.Catcher.PublishSoon(true)
    addon.Events.Fire("CAUGHT_CHANGED")
end

function developmentCommands.time(arguments)
    local minutes = tonumber((arguments or ""):match("(%d+)")) or 10
    AzeCaught.Journal("INFORMATION", "dev.time", "active time was fast-forwarded", { minutes = minutes })
    for _ = 1, math.floor(minutes * 60 / AzeCaught.MAXIMUM_TICK) do
        local result = AzeCaught.Tick(AzeCaught.MAXIMUM_TICK, now())
        if result.died then printLine("the companion died while fast-forwarding") break end
    end
    addon.Events.Fire("CAUGHT_CHANGED"); commands.state()
end
function developmentCommands.give(arguments)
    local gold = tonumber((arguments or ""):match("(%d+)")) or 100
    addon.Wallet.Earn(me(), gold * 10000, "dev", now(), "give")
    addon.Events.Fire("CAUGHT_CHANGED"); commands.wallet()
end
function developmentCommands.force()
    AzeCaught.forceNextCatch = true
    printLine("the next roll catches")
end
function developmentCommands.need(arguments)
    local need, value = (arguments or ""):match("^%s*(%a+)%s+(%d+)")
    local companion = AzeCaught.Active()
    if not companion or not companion[need or ""] or type(companion[need]) ~= "number" then printLine("need <hunger|thirst|affection|energy> <0-100>") return end
    companion[need] = addon.Utility.Clamp(tonumber(value), 0, 100)
    AzeCaught.Journal("INFORMATION", "dev.need", "a need was set by hand", { need = need, value = companion[need] })
    addon.Events.Fire("CAUGHT_CHANGED"); commands.state()
end
-- /ggd caught hearts <n>: sets the companion's hearts (negative too), to see the pet view's heart states
function developmentCommands.hearts(arguments)
    local value = tonumber((arguments or ""):match("(%-?%d+)"))
    local companion = AzeCaught.Active()
    if not companion or not value then printLine("hearts <n> (needs a companion)") return end
    companion.hearts = addon.Utility.Clamp(value, -AzeCaught.MAXIMUM_HEARTS, AzeCaught.MAXIMUM_HEARTS)
    AzeCaught.Journal("INFORMATION", "dev.hearts", "the hearts were set by hand", { hearts = companion.hearts })
    addon.Events.Fire("CAUGHT_CHANGED"); commands.state()
end
-- /ggd caught emote: the shown companion models play an idle emote within a second (no 90-240 s wait)
function developmentCommands.emote()
    addon.ModelView.ForceAmbient(Api.Clock())
    printLine("an idle emote plays within a second on every shown companion model (the pet view, the companion panel)")
end
-- /ggd caught week: settles the ended guild board periods now (no 60 s wait) and prints what was paid
function developmentCommands.week()
    printLine(("guild board payout %d (base units)"):format(Catcher.RunPayout()))
end
-- /ggd caught effect [throw|escape|snap] [unit]: plays an effect at the target (no throw) and prints which path it took
-- and why (debugging the effects)
function developmentCommands.effect(arguments)
    local first, second = (arguments or ""):lower():match("^%s*(%S*)%s*(%S*)")
    local kind = (first == "escape" or first == "snap" or first == "throw") and first or "throw"
    local unit = (kind == first and second or first)
    unit = (unit and unit ~= "") and unit or "target"
    local details
    if kind == "throw" then
        Catcher.lastEffect = nil
        details = Catcher.PlayRopeEffect(unit)
    else
        details = Catcher.PlayFailEffect(kind, unit)
    end
    printLine("effect " .. kind .. ": " .. keyValues(details or {}))
end
-- /ggd caught gender [unit]: what the client tells about the gender and model of the target (default) or `unit`: UnitSex
-- (2 male, 3 female) and the model file / display id of the unit's own model next to the one the npc id loads. Read
-- again after a second, when the models have loaded. Run it on a male and a female of the same NPC: if their unit.file
-- differs, the caught creature's look can be stored per companion.
function developmentCommands.gender(arguments)
    local unit = ((arguments or ""):match("^%s*(%S*)") or ""):lower()
    unit = unit ~= "" and unit or "target"
    local sexNames = { ["1"] = "neutral", ["2"] = "male", ["3"] = "female" }
    local function report(probe, when)
        local sex = sexNames[probe.UnitSex] and (probe.UnitSex .. " " .. sexNames[probe.UnitSex]) or probe.UnitSex
        printLine(("gender %s (%s): sex %s, race %s, npc %s | unit model file %s display %s | npc model file %s display %s")
            :format(unit, when, tostring(sex), tostring(probe.UnitRace), tostring(probe.npc), tostring(probe["unit.file"]),
                tostring(probe["unit.display"]), tostring(probe["npc.file"]), tostring(probe["npc.display"])))
        AzeCaught.Journal("DEBUG", "dev.gender", "the gender of a unit was probed (" .. when .. ")", probe)
    end
    local probe = Api.GenderProbe(unit)
    report(probe, "now")
    if C_Timer then
        C_Timer.After(1, function()
            addon.Log.Protected("dev.gender", "the gender probe failed", function() report(Api.GenderProbeReread(probe), "after 1 s") end)
        end)
    end
end
-- /ggd caught look [<display id>]: the shown companion gets the next look its NPC has (male /
-- female, colours), or the given display id. To fix a companion whose look is the wrong one.
function developmentCommands.look(arguments)
    local uid = AzeCaught.Active() and AzeCaught.Active().uid
    local companion = AzeCaught.Companion(uid)
    if not companion then printLine("look: no companion") return end
    local wanted = tonumber((arguments or ""):match("(%d+)"))
    if not wanted then
        -- the NPC's looks the client loads, the first that is not the current one
        local seen = {}
        for _ = 1, Catcher.DISPLAY_TRIES * 2 do
            local display = Catcher.CreatureDisplay(companion.npc)
            if display and display ~= companion.disp then wanted = display break end
            if display then seen[display] = true end
        end
        if not wanted then
            printLine(("look: %s (npc %d) shows the only look the client loaded: %s"):format(uid, companion.npc,
                table.concat(addon.Utility.SortedKeys(seen), ", ")))
            return
        end
    end
    local before = companion.disp
    if not AzeCaught.SetDisplay(uid, wanted) then printLine("look: refused (bad id or read-only data)") return end
    printLine(("look: %s (npc %d) %s -> %d"):format(uid, companion.npc, tostring(before), wanted))
    addon.Events.Fire("CAUGHT_CHANGED")
    Catcher.PublishSoon(true)
end
-- /ggd caught hint: shows (or hides again) the first-throw arrow on every rope icon
function developmentCommands.hint()
    Catcher.forceHint = not Catcher.forceHint
    Catcher.hintPrinted = false
    printLine("first-throw arrow forced " .. (Catcher.forceHint and "on" or "off"))
    Catcher.RefreshIcons()
end

-- /ggd caught dungeonprobe: what the client tells about the target here (ok/secret/missing/error per read), in chat and
-- in the journal; the target's name only in chat
function developmentCommands.dungeonprobe()
    local inCombat = Api.InCombat()
    local rows = Api.ProbeUnit("target", inCombat)
    local display = Catcher.CaptureDisplay("target")
    rows[#rows + 1] = { check = "display", status = display and "ok" or "missing", value = display }
    local modelFile = captureModel and readInteger(captureModel, "GetModelFileID", 1)
    rows[#rows + 1] = { check = "modelFile", status = modelFile and "ok" or "missing", value = modelFile }
    local encounter = Catcher.lastEncounter
    rows[#rows + 1] = { check = "encounter", status = encounter and "ok" or "missing",
        value = encounter and (tostring(encounter.id) .. " " .. tostring(encounter.name)) or nil }
    local details = { combat = tostring(inCombat), instance = Api.InInstance() or "none" }
    printLine(("dungeon probe: %s, instance %s"):format(inCombat and "in combat" or "out of combat", details.instance))
    for _, row in ipairs(rows) do
        local shown = row.status == "ok" and tostring(row.value) or nil
        printLine(("  %s: %s%s"):format(row.check, row.status, shown and (" " .. shown) or ""))
        details[row.check] = row.status .. ((shown and row.check ~= "name") and (" " .. shown) or "")
    end
    AzeCaught.Journal("INFORMATION", "dungeon.probe", "dungeon probe", details)
end

-- /ggd caught reset [all]: starts AzeCaught over (settings and journal stay; "all" also clears the wallet)
function developmentCommands.reset(arguments)
    local word = ((arguments or ""):match("^%s*(%S*)") or ""):lower()
    if word ~= "" and word ~= "all" then printLine("reset [all]") return end
    if addon.Store.db.readonly then printLine("the saved data is read-only: nothing was reset") return end
    local summary = AzeCaught.Reset(word == "all")
    Catcher.noted, Catcher.notedCount, Catcher.dumps = {}, 0, {}
    Catcher.fought, Catcher.foughtCount, Catcher.foughtLevel = {}, 0, {}
    Catcher.hintPrinted = false
    printLine(("AzeCaught reset: %d found (%d caught) cleared%s%s; the next catch is guaranteed again, the arrow shows until the next throw"):format(
        summary.found, summary.caught, summary.companion and ", companion released" or "", summary.wallet and ", wallet cleared" or ""))
    addon.Events.Fire("CAUGHT_CHANGED"); Catcher.RefreshIcons()
end
-- "/ggd reset" is easy to type for "/ggd caught reset": the dev build takes both
if addon.IS_DEVELOPMENT_BUILD then
    addon.SlashCommands.reset = function(arguments) addon.SlashCommands.caught("reset " .. (arguments or "")) end
end

-- /ggd caught dummy [off] (also /ggd arena dummy): a fake guild member with a companion in the Guild list, to test the
-- arena alone. Memory only (Games.simulated: never stored, never sent; gone after a reload). It
-- accepts my challenges on the first arena tick after Arena.DUMMY_DELAY.
function developmentCommands.dummy(arguments)
    local Arena = addon.Arena
    if ((arguments or ""):match("^%s*(%S*)") or ""):lower() == "off" then
        addon.Games.simulated[Arena.DUMMY_NAME] = nil
        printLine("the arena dummy is gone")
    else
        local team = {}
        for _, companion in ipairs(AzeCaught.Roster()) do
            if #team < Arena.TEAM_SIZE then team[#team + 1] = Arena.Fighter(companion) end
        end
        addon.Games.simulated[Arena.DUMMY_NAME] = Arena.DummyRecord(team, now())
        printLine(Arena.DUMMY_NAME .. " joined the guild (memory only): pick it in AzeCaught > Arena > Fights, it accepts after " .. Arena.DUMMY_DELAY .. " s")
    end
    AzeCaught.Journal("INFORMATION", "dev.dummy", "the arena dummy was changed", { on = addon.Games.simulated[Arena.DUMMY_NAME] ~= nil })
    addon.Events.Fire("GAMES_CHANGED"); addon.Events.Fire("CAUGHT_CHANGED")
end
-- /ggd caught request [gold] (also /ggd arena request): the dummy challenges me (it joins first if needed)
function developmentCommands.request(arguments)
    local Arena = addon.Arena
    if not addon.Games.simulated[Arena.DUMMY_NAME] then developmentCommands.dummy("") end
    local gold = tonumber((arguments or ""):match("(%d+)")) or 0
    local id = Arena.DummyChallenge(addon.Games.simulated[Arena.DUMMY_NAME], me(), gold * 10000, now())
    AzeCaught.Journal("INFORMATION", "dev.request", "the arena dummy challenged me", { id = id, wager = gold * 10000 })
    Catcher.ArenaTick(true)
    addon.Events.Fire("GAMES_CHANGED"); addon.Events.Fire("CAUGHT_CHANGED")
end

-- the Fights page's dev buttons: each runs the /ggd arena command of the same word
local DEV_ARENA_WORDS = { dummy = true, request = true, skip = true, crowd = true, latebet = true, members = true, accept = true,
    decline = true, expire = true, reveal = true, clear = true }
if addon.IS_DEVELOPMENT_BUILD then
    function Catcher.DevArena(word, arguments) if DEV_ARENA_WORDS[word] then developmentCommands[word](arguments or "") end end
    function Catcher.DevArenaRequest(gold) developmentCommands.request(tostring(gold or 0)) end
    function Catcher.DevArenaSkip() developmentCommands.skip() end
end

local function devArenaDone(event, text, data)
    AzeCaught.Journal("INFORMATION", "dev." .. event, text, data or {})
    printLine(text)
    Catcher.ArenaTick(true)
    addon.Events.Fire("GAMES_CHANGED"); addon.Events.Fire("CAUGHT_CHANGED")
end

-- the fight selected on the Fights page (the dev buttons act on it)
local function selectedFight() return addon.ArenaView.state.selected end

-- /ggd arena crowd: fake bettors bet on both sides of the selected open fight
function developmentCommands.crowd()
    local count, reason = addon.Arena.DevCrowd(addon.Games.AllRecords(), addon.Games.simulated, me(), selectedFight(), now())
    devArenaDone("crowd", count and ("%d fake bettors bet on the selected fight"):format(count)
        or "select an open fight first (" .. tostring(reason) .. ")", { id = selectedFight(), bets = count })
end

-- /ggd arena latebet: a fake bet stamped at the selected fight's fight time (it must stay out of the pot)
function developmentCommands.latebet()
    local ok, reason = addon.Arena.DevLateBet(addon.Games.AllRecords(), addon.Games.simulated, me(), selectedFight(), now())
    devArenaDone("latebet", ok and "a late fake bet was placed on the selected fight" or "select an accepted fight first (" .. tostring(reason) .. ")",
        { id = selectedFight() })
end

-- /ggd arena members: fake members for every greyed reason in the dropdown
function developmentCommands.members()
    local names = addon.Arena.DevMembers(addon.Games.simulated, now())
    devArenaDone("members", "fake members joined (memory only): " .. table.concat(names, ", "), { count = #names })
end

-- /ggd arena accept | decline: the dummy answers my waiting challenge to it now
function developmentCommands.accept()
    local count = addon.Arena.DevAnswer(addon.Games.simulated, me(), now(), true)
    devArenaDone("accept", count > 0 and "the arena dummy accepted with its own wager" or "no waiting challenge to the arena dummy", { answered = count })
end
function developmentCommands.decline()
    local count = addon.Arena.DevAnswer(addon.Games.simulated, me(), now(), false)
    devArenaDone("decline", count > 0 and "the arena dummy declined" or "no waiting challenge to the arena dummy", { answered = count })
end

-- /ggd arena expire | reveal: fake fights jump past their time to live / past the reveal time
function developmentCommands.expire()
    local count = addon.Arena.DevShift(addon.Games.AllRecords(), addon.Games.simulated, me(), now(), "expire")
    devArenaDone("expire", ("%d waiting fake challenge(s) expired"):format(count), { fights = count })
end
function developmentCommands.reveal()
    local count = addon.Arena.DevShift(addon.Games.AllRecords(), addon.Games.simulated, me(), now(), "reveal")
    devArenaDone("reveal", ("%d unwatched fake fight(s) settle now"):format(count), { fights = count })
end

-- /ggd arena clear: every fake member, bettor, time shift and the dummy are gone
function developmentCommands.clear()
    local count = addon.Arena.DevClear(addon.Games.simulated)
    devArenaDone("clear", ("%d fake record(s) removed"):format(count), { records = count })
end

-- /ggd caught skip (also /ggd arena skip): the dummy's accepted fights are decided now (no 5 minute wait)
function developmentCommands.skip()
    local count = addon.Arena.SkipDummyWait(addon.Games.AllRecords(), me(), now())
    AzeCaught.Journal("INFORMATION", "dev.skip", "the dummy fights' waiting time was cut short", { fights = count })
    printLine(count > 0 and ("%d dummy fight(s) decided now"):format(count) or "no accepted fight with the arena dummy is waiting")
    Catcher.ArenaTick(true)
    addon.Events.Fire("CAUGHT_CHANGED")
end

-- adds the current target (or a test NPC) as caught, without a roll
function developmentCommands.add()
    local snapshot = Api.UnitSnapshot("target")
    local npcInformation = snapshot and snapshot.npc and { npc = snapshot.npc, name = snapshot.name, level = snapshot.level,
        classification = snapshot.classification, display = Catcher.CaptureDisplay("target"), stats = Api.UnitStats("target") }
        or { npc = 299, name = "Young Wolf", level = 2, classification = "normal" }
    local entry = AzeCaught.NoteFound(npcInformation, now())
    if entry then
        local before = {}
        for uid in pairs(AzeCaught.State().roster) do before[uid] = true end
        entry.caught = entry.caught + 1
        AzeCaught.Reconcile()
        -- the new companion keeps the target's own look, as a real catch does
        local added
        for uid, companion in pairs(AzeCaught.State().roster) do
            if not before[uid] and companion.npc == npcInformation.npc then added = uid end
        end
        if added and npcInformation.display then AzeCaught.SetDisplay(added, npcInformation.display) end
        AzeCaught.Journal("INFORMATION", "dev.add", "an NPC was added as caught by hand",
            { npc = npcInformation.npc, name = entry.n, uid = added, display = npcInformation.display, npcDisplay = entry.disp })
        if snapshot and snapshot.npc then
            AzeCaught.Journal("INFORMATION", "catch.dump", "everything the client told about the caught NPC (dev add)", Api.UnitDump("target"))
        end
        printLine("added " .. entry.n .. " (" .. npcInformation.npc .. ")")
    end
    addon.Events.Fire("CAUGHT_CHANGED")
end

-- /ggd caught setup [items|boost]: one start state for testing. Without a word: the roster filled up to one arena team,
-- SETUP_GOLD gold, SETUP_ITEMS of every catalog item, the window on the Inventory tab. "items": only the items. "boost":
-- everything plus every booster running.
local SETUP_GOLD, SETUP_ITEMS = 3000, 3
-- test NPCs that fill the roster up to one arena team
local SETUP_ROSTER = { { 299, "Young Wolf", 2 }, { 1984, "Young Thistle Boar", 3 }, { 1512, "Duskbat", 4 }, { 2956, "Adult Plainstrider", 5 } }
function developmentCommands.setup(arguments)
    local word = ((arguments or ""):match("^%s*(%S*)") or ""):lower()
    local done = {}
    if word ~= "items" then
        local added = 0
        for _, monster in ipairs(SETUP_ROSTER) do
            if #AzeCaught.Roster() >= addon.Arena.TEAM_SIZE then break end
            local entry = AzeCaught.NoteFound({ npc = monster[1], name = monster[2], level = monster[3], classification = "normal" }, now())
            if entry then
                entry.caught = entry.caught + 1
                AzeCaught.Reconcile()
                added = added + 1
            end
        end
        if added > 0 then done[#done + 1] = added .. " companion(s)" end
        if not AzeCaught.Active() then
            local first = AzeCaught.Roster()[1]
            if first and AzeCaught.Select(first.uid, now()) then done[#done + 1] = "companion " .. first.n end
        end
        if addon.Wallet.Earn(me(), SETUP_GOLD * 10000, "dev", now(), "setup") then done[#done + 1] = SETUP_GOLD .. " AzeCoin" end
    end
    local inventory = addon.Items.Inventory()
    local given = 0
    for _, item in ipairs(addon.Items.CATALOG) do
        -- the boss books stay out (one each would fill the bags): /ggd dungeon book gives one
        local bossBook = item.ability and addon.DuelAbilities.Get(item.ability).boss
        if not bossBook then
            inventory[item.id] = math.min(addon.Items.MAXIMUM_STACK, math.max(addon.Items.Count(item.id), SETUP_ITEMS))
            given = given + 1
        end
    end
    done[#done + 1] = SETUP_ITEMS .. "x every item (" .. given .. ", boss books left out)"
    if word == "boost" then
        for _, item in ipairs(addon.Items.CATALOG) do
            if item.duration then addon.Items.Boosts()[item.id] = now() + item.duration end
        end
        done[#done + 1] = "boosters running"
    end
    AzeCaught.Journal("INFORMATION", "dev.setup", "the dev start state was set", { mode = word ~= "" and word or "all" })
    addon.Events.Fire("CAUGHT_CHANGED")
    addon.Events.Fire("ITEMS_CHANGED")
    if word ~= "items" then
        addon.UI.ShowFull()
        addon.GamesTab.SelectGame("caught")
        addon.AzeCaughtPanel.SelectView("inventory")
    end
    Catcher.RefreshIcons()
    printLine("setup: " .. table.concat(done, ", "))
end

addon.SlashCommands.caught = function(arguments)
    local word, rest = (arguments or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = (word or ""):lower()
    AzeCaught.Journal("DEBUG", "command", "a command was typed", { command = word ~= "" and word or "(open)", arguments = rest })
    if word == "" then
        addon.UI.ShowFull()
        if addon.GamesTab.SelectGame then addon.GamesTab.SelectGame("caught") end
        return
    end
    local handler = commands[word] or (addon.IS_DEVELOPMENT_BUILD and developmentCommands[word])
    if handler then handler(rest) return end
    local words = addon.Utility.SortedKeys(commands)
    if addon.IS_DEVELOPMENT_BUILD then for _, name in ipairs(addon.Utility.SortedKeys(developmentCommands)) do words[#words + 1] = name end end
    printLine(addon.SLASH_COMMANDS[1] .. " caught [" .. table.concat(words, "|") .. "]")
end

-- /gg caught arena: opens the arena view; the dev build also takes the fake events (dummy [off], request [gold], skip,
-- crowd, latebet, members, accept, decline, expire, reveal, clear)
function commands.arena(arguments)
    local word, rest = (arguments or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = (word or ""):lower()
    if addon.IS_DEVELOPMENT_BUILD and DEV_ARENA_WORDS[word] then developmentCommands[word](rest) return end
    addon.UI.ShowFull()
    if addon.GamesTab.SelectGame then addon.GamesTab.SelectGame("caught") end
    addon.AzeCaughtPanel.SelectView("arena")
end
addon.SlashCommands.arena = function(arguments) commands.arena(arguments) end

-- /gg gift: one Final Trap, once per character.
addon.SlashCommands.gift = function()
    local count, reason = addon.Items.ClaimGift("trapFinal")
    local name = addon.Items.Get("trapFinal").name
    if count then
        addon.Print("|cff66ff66" .. Format(Text["A gift: you got a {item}. Find it in the Inventory and at your target."], { item = name }) .. "|r")
        Api.PlaySound(Api.SoundKitFor({ "UI_EPICLOOT_TOAST", "LOOTWINDOWCOINSOUND", "IG_QUEST_LIST_COMPLETE" }))
        addon.Events.Fire("ITEMS_CHANGED")
    elseif reason == "claimed" then
        addon.Print(Text["This gift was already claimed on this character."])
    elseif reason == "owned" then
        addon.Print(Format(Text["You already have a {item}: use it first, the gift stays for later."], { item = name }))
    elseif reason == "readonly" then
        addon.Print(Text["Saved data is read-only in this session."])
    end
end

-- /gg caught name <text>: the nickname of the active companion (once per companion)
function commands.name(arguments)
    local companion = AzeCaught.Active()
    if not companion then addon.Print(Text["You have no companion."]) return end
    Catcher.Rename(companion.uid, arguments or "")
end

-- Why a nickname was refused, as a player line.
---@param refusal string|nil
---@return string
function Catcher.RenameRefusalText(refusal)
    if refusal == "toolong" then return Format(Text["A nickname has at most {n} characters."], { n = AzeCaught.MAXIMUM_NICK_CHARACTERS }) end
    if refusal == "readonly" then return Text["Saved data is read-only in this session."] end
    if refusal == "named" then return Text["It already has its nickname: a companion is named once."] end
    if refusal == "empty" then return Text["Type a nickname first."] end
    return Text["That nickname cannot be used."]
end

-- Gives a companion its nickname (once), says so in chat, refreshes the views and publishes. Returns true when it was
-- stored, else false and the refusal line (also printed).
---@param uid string
---@param text string
---@return boolean
---@return string|nil refusalText
function Catcher.Rename(uid, text)
    local species = addon.Utility.ChatSafe(AzeCaught.SpeciesName(AzeCaught.Companion(uid)))
    local nick, refusal = AzeCaught.SetNickname(uid, text)
    if not nick then
        local line = Catcher.RenameRefusalText(refusal)
        addon.Print(line)
        return false, line
    end
    addon.Print(Format(Text["{species} is now called {name}."], { species = species, name = addon.Utility.ChatSafe(nick) }))
    addon.Events.Fire("CAUGHT_CHANGED")
    Catcher.PublishSoon(true)
    return true
end

-- /ggd caught unname: takes the shown companion's nickname away, to try the naming again
function developmentCommands.unname()
    local uid = AzeCaught.Active() and AzeCaught.Active().uid
    if not uid or not AzeCaught.ClearNickname(uid) then printLine("unname: no companion with a nickname") return end
    printLine("unname: " .. uid .. " has no nickname now")
    addon.Events.Fire("CAUGHT_CHANGED")
    Catcher.PublishSoon(true)
end

-- /gg caught icon [on|off|x <n>|y <n>|size <n>|reset]
function commands.icon(arguments) addon.AzeCaughtOptions.Command(arguments) end

-- /gg caught duelicon [on|off]  the duel icon at a targeted NPC (no word: toggles)
function commands.duelicon(arguments)
    local word = (arguments or ""):lower():match("^%s*(%a*)")
    addon.AzeCaughtOptions.SetNpcDuelIcon(word == "on" and true or word == "off" and false or nil)
    addon.Print(addon.Duels.Settings().npcIcon and Text["NPC duel icon: on"] or Text["NPC duel icon: off"])
end

-- /gg catch [mouseover|focus]: the throw for macros (/target X then /gg catch)
addon.SlashCommands.catch = function(arguments)
    local unit = ((arguments or ""):match("^%s*(%S*)") or ""):lower()
    Catcher.Throw((unit == "mouseover" or unit == "focus") and unit or "target")
end

-- /gg notify on|off
addon.SlashCommands.notify = function(arguments) commands.notify(arguments) end
