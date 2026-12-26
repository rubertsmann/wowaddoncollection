local addonName, addon = ...

-- The ONLY file of this addon that calls WoW client functions for game logic: random numbers, sounds, and (through
-- LibGuildSync's Guild) my identity and the guild roster. Every call is guarded: a missing API never breaks a play.
---@class ApiModule
local Api = {}
addon.Api = Api

local Guild = LibStub("LibGuildSync-1.0").Guild

---@return boolean
function Api.IsGuilded() return Guild.IsGuilded() end
---@return PlayerInformation
function Api.GetPlayerInformation() return Guild.GetPlayerInformation() end
function Api.RequestRoster() return Guild.RequestRoster() end
---@return table<string, boolean>
function Api.GetGuildRoster() return Guild.GetGuildRoster() end

-- Whether the last guild roster showed this canonical name online (nil: not in it).
---@param playerName string
---@return boolean|nil
function Api.IsOnline(playerName) return Guild.IsOnline(playerName) end

-- A number in [0, 1) for game outcomes (Games.Flip and Slots.Spin take it as their random function; tests inject their own).
---@return number
function Api.Random() return math.random() end

-- The coin sound played on a won flip, or nil when this client has no such sound kit.
---@return integer|nil
function Api.CoinSoundKit()
    return SOUNDKIT and (SOUNDKIT.LOOT_WINDOW_COIN_SOUND or SOUNDKIT.IG_BACKPACK_COIN_SELECT) or nil
end

-- The first of `soundNames` this client's SOUNDKIT table has, or nil.
---@param soundNames string[]
---@return integer|nil
function Api.SoundKitFor(soundNames)
    if not SOUNDKIT then return nil end
    for _, soundName in ipairs(soundNames) do
        if SOUNDKIT[soundName] then return SOUNDKIT[soundName] end
    end
    return nil
end

-- Plays a sound kit; never raises (a missing sound must not break a play).
---@param soundKitID integer|nil
function Api.PlaySound(soundKitID)
    if soundKitID and PlaySound then
        local ok, errorMessage = pcall(PlaySound, soundKitID)
        if not ok then addon.Log.Debug("api.call", "a client function raised an error", { call = "PlaySound", error = tostring(errorMessage) }) end
    end
end

-- Plays the first of `soundNames` this client knows; nothing when it knows none.
---@param soundNames string[]
function Api.PlaySoundNamed(soundNames) Api.PlaySound(Api.SoundKitFor(soundNames)) end

------------------------------------------------------------------ AZEcaught: units
-- This client (Retail-based Forever, build 70959) FORBIDS addons the combat log (registering it shows the "reserved for
-- the Blizzard UI" dialog) and hands out SECRET values in combat and instances (health, name, GUID, ...): comparing,
-- indexing or doing arithmetic on one raises an error. So AZEcaught only reads units, and every value read goes through
-- Api.NotSecret: a secret reads as nil (unknown).

-- `value`, or nil when the client hides it (a secret). Clients without secrets have no issecretvalue.
---@param value any
---@return any
function Api.NotSecret(value)
    local isSecret = rawget(_G, "issecretvalue")
    if isSecret and isSecret(value) then return nil end
    return value
end
local NotSecret = Api.NotSecret

-- GetTime(): seconds with fractions, for throw windows and the active-time ticker.
---@return number
function Api.Clock() return GetTime and GetTime() or 0 end

---@return integer
function Api.PlayerLevel()
    local ok, level = pcall(UnitLevel, "player")
    level = ok and NotSecret(level) or nil
    return type(level) == "number" and level > 0 and level or 1
end

---@param unit string
---@return string|nil
function Api.UnitGuid(unit)
    if not UnitGUID then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    guid = ok and NotSecret(guid) or nil
    return type(guid) == "string" and guid or nil
end

-- The unit token that currently shows `guid` (nameplate, target, ...), or nil.
---@param guid string
---@return string|nil
function Api.UnitTokenFromGuid(guid)
    if not UnitTokenFromGUID or type(guid) ~= "string" then return nil end
    local ok, unit = pcall(UnitTokenFromGUID, guid)
    unit = ok and NotSecret(unit) or nil
    return type(unit) == "string" and unit or nil
end

-- true / false, or nil when the client hides it.
---@param unit string
---@return boolean|nil
function Api.IsDead(unit)
    if not UnitIsDead then return nil end
    local ok, dead = pcall(UnitIsDead, unit)
    if not ok then return nil end
    dead = NotSecret(dead)
    if dead == nil then return nil end
    return dead and true or false
end

-- true when `unit` has the player on its threat list (it is fighting the player), nil when unknown.
---@param unit string
---@return boolean|nil
function Api.IsFightingMe(unit)
    if not UnitThreatSituation then return nil end
    local ok, situation = pcall(UnitThreatSituation, "player", unit)
    if not ok then return nil end
    situation = NotSecret(situation)
    return situation ~= nil and true or false
end

---@class UnitSnapshot
---@field guid string
---@field npc integer|nil
---@field name string|nil nil when hidden
---@field level integer|nil nil when hidden (a skull level is reported as player level + 10)
---@field hiddenLevel true|nil the level shows "??" (`level` is then only a lower bound)
---@field classification string "normal" when hidden
---@field health number|nil fraction 0..1, nil when hidden
---@field hostile boolean|nil nil when hidden
---@field dead boolean|nil nil when hidden
---@field tapDenied boolean|nil nil when the client does not say
---@field fighting boolean|nil the unit has me on its threat list; nil when the client does not say
---@field faction string|nil "Alliance", "Horde", "Neutral" (UnitFactionGroup, English token); nil for most monsters

---@param func function|nil
---@param ... any
---@return any value (nil when the function is missing, raised, or the value is a secret)
local function read(func, ...)
    if not func then return nil end
    local ok, value = pcall(func, ...)
    if not ok then return nil end
    return NotSecret(value)
end

-- The health of `unit` in percent (0 to 100), or nil when the client hides it, the function is missing or the maximum
-- is 0.
---@param unit string
---@return number|nil
function Api.HealthPercent(unit)
    local health, maximum = read(UnitHealth, unit), read(UnitHealthMax, unit)
    if type(health) ~= "number" or type(maximum) ~= "number" or maximum <= 0 then return nil end
    return health / maximum * 100
end

-- True when another player or group tagged `unit` (its kill is not mine), nil when the client does not say.
---@param unit string
---@return boolean|nil
function Api.IsTapDenied(unit)
    local denied = read(UnitIsTapDenied, unit)
    if denied == nil then return nil end
    return denied and true or false
end

-- What AZEcaught can know about a unit, or nil when there is no unit (or its GUID is hidden). Never raises.
---@param unit string
---@return UnitSnapshot|nil
function Api.UnitSnapshot(unit)
    local ok, snapshot = pcall(function()
        if read(UnitExists, unit) == false then return nil end
        local guid = Api.UnitGuid(unit)
        if not guid then return nil end
        local health, healthMaximum = read(UnitHealth, unit), read(UnitHealthMax, unit)
        local level = read(UnitLevel, unit)
        local hiddenLevel = type(level) == "number" and level < 0 or nil
        if hiddenLevel then level = Api.PlayerLevel() + 10 end
        -- UnitCanAttack answers 1/nil here: nil after a successful call is "cannot attack"; only a secret is unknown
        local canAttack
        if UnitCanAttack then
            local okAttack, answer = pcall(UnitCanAttack, "player", unit)
            local isSecret = rawget(_G, "issecretvalue")
            if okAttack and not (isSecret and isSecret(answer)) then canAttack = answer and true or false end
        end
        local name = read(UnitName, unit)
        local classification = read(UnitClassification, unit)
        local faction = read(UnitFactionGroup, unit)
        return { faction = type(faction) == "string" and faction ~= "" and faction or nil, guid = guid, npc = addon.AzeCaught.NpcIDFromGuid(guid), name = type(name) == "string" and name or nil,
            level = type(level) == "number" and level or nil, hiddenLevel = hiddenLevel,
            classification = type(classification) == "string" and classification or "normal",
            health = (type(health) == "number" and type(healthMaximum) == "number" and healthMaximum > 0) and health / healthMaximum or nil,
            hostile = canAttack, dead = Api.IsDead(unit),
            tapDenied = Api.IsTapDenied(unit), fighting = Api.IsFightingMe(unit) }
    end)
    if not ok then
        addon.AzeCaught.Journal("WARNING", "api.unit", "reading a unit failed", { unit = unit, error = tostring(snapshot) })
        return nil
    end
    return snapshot
end

-- One client read for the probe: "ok" and the value, "secret", "missing" (no such function, or nil) or "error" and the
-- message. A secret value is never compared, indexed or printed.
---@param func function|nil
---@return string status
---@return any value
local function probeRead(func, ...)
    if type(func) ~= "function" then return "missing" end
    local ok, value = pcall(func, ...)
    if not ok then return "error", tostring(value):sub(1, 80) end
    local isSecret = rawget(_G, "issecretvalue")
    if isSecret and isSecret(value) then return "secret" end
    if value == nil then return "missing" end
    return "ok", value
end
Api.ProbeRead = probeRead

local probeTooltip
-- An own hidden tooltip for the probe (the game's tooltip stays untouched), or nil when it cannot be made.
---@return table|nil
function Api.ProbeTooltip()
    if not probeTooltip then
        local ok, tip = pcall(CreateFrame, "GameTooltip", "GuildGamesProbeTip", UIParent, "GameTooltipTemplate")
        if not ok or not tip then return nil end
        probeTooltip = tip
    end
    return probeTooltip
end

-- Every read the Endtrap could use on `unit`, for the dungeon probe: a list of { check, status, value }. The protected
-- range check (CheckInteractDistance) is only called out of combat: in combat the client blocks the addon for it.
---@param unit string
---@param inCombat boolean
---@return { check: string, status: string, value: any }[]
function Api.ProbeUnit(unit, inCombat)
    local rows = {}
    local function add(check, status, value) rows[#rows + 1] = { check = check, status = status, value = value } end
    local function call(check, func, ...) add(check, probeRead(func, ...)) end
    call("exists", UnitExists, unit)
    local guidStatus, guid = probeRead(UnitGUID, unit)
    add("guid", guidStatus, guidStatus == "ok" and type(guid) == "string" and (guid:match("^([^-]+)") or "?") or nil)
    add("npc", guidStatus == "ok" and addon.AzeCaught.NpcIDFromGuid(guid) and "ok" or "missing",
        guidStatus == "ok" and addon.AzeCaught.NpcIDFromGuid(guid) or nil)
    call("name", UnitName, unit)
    call("level", UnitLevel, unit)
    call("classification", UnitClassification, unit)
    call("creatureType", UnitCreatureType, unit)
    call("canAttack", UnitCanAttack, "player", unit)
    call("tapDenied", UnitIsTapDenied, unit)
    call("dead", UnitIsDead, unit)
    call("faction", UnitFactionGroup, unit)
    call("threat", UnitThreatSituation, "player", unit)
    call("health", UnitHealth, unit)
    call("healthMax", UnitHealthMax, unit)
    local plateStatus, plate = probeRead(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit)
    add("nameplate", plateStatus, plateStatus == "ok" and plate and "yes" or nil)
    if inCombat then
        add("interact3", "skipped"); add("interact4", "skipped")
    else
        call("interact3", CheckInteractDistance, unit, 3)
        call("interact4", CheckInteractDistance, unit, 4)
    end
    call("instance", function() return select(2, IsInInstance()) end)
    -- more reads that might name the creature when the GUID and the name are hidden
    call("sex", UnitSex, unit)
    call("family", UnitCreatureFamily, unit)
    call("powerType", UnitPowerType, unit)
    call("raidIcon", GetRaidTargetIndex, unit)
    call("bossMob", rawget(_G, "UnitIsBossMob"), unit)
    call("instanceName", function() return (GetInstanceInfo()) end)
    call("instanceID", function() return (select(8, GetInstanceInfo())) end)
    call("boss1", UnitExists, "boss1")
    call("boss1Name", UnitName, "boss1")
    local bossStatus, bossGuid = probeRead(UnitGUID, "boss1")
    add("boss1Npc", bossStatus, bossStatus == "ok" and type(bossGuid) == "string" and addon.AzeCaught.NpcIDFromGuid(bossGuid) or nil)
    local tooltipInfo = rawget(_G, "C_TooltipInfo")
    local getUnitInfo = tooltipInfo and tooltipInfo.GetUnit
    call("infoGuid", getUnitInfo and function() return getUnitInfo(unit).guid end)
    call("infoLine1", getUnitInfo and function() return getUnitInfo(unit).lines[1].leftText end)
    call("infoLine2", getUnitInfo and function() return getUnitInfo(unit).lines[2].leftText end)
    local tip = Api.ProbeTooltip and Api.ProbeTooltip()
    if tip then pcall(tip.SetOwner, tip, UIParent, "ANCHOR_NONE"); pcall(tip.SetUnit, tip, unit) end
    for line = 1, 3 do
        call("tipLine" .. line, tip and function() return _G["GuildGamesProbeTipTextLeft" .. line]:GetText() end)
    end
    if tip then pcall(tip.Hide, tip) end
    return rows
end

-- The uiMapID the player stands in, or nil when the client does not say (no C_Map, a loading screen, a secret).
---@return integer|nil
-- My faction as the client's English token ("Alliance", "Horde", "Neutral" for an unchosen Pandaren), nil when unknown.
---@return string|nil
function Api.PlayerFaction()
    local faction = read(UnitFactionGroup, "player")
    return type(faction) == "string" and faction ~= "" and faction or nil
end

function Api.PlayerMapID()
    local mapApi = C_Map
    local mapID = read(mapApi and mapApi.GetBestMapForUnit, "player")
    return type(mapID) == "number" and mapID > 0 and math.floor(mapID) or nil
end

-- The client's (localized) name of a uiMapID, or nil.
---@param mapID integer|nil
---@return string|nil
function Api.MapName(mapID)
    local mapApi = C_Map
    if type(mapID) ~= "number" then return nil end
    local information = read(mapApi and mapApi.GetMapInfo, mapID)
    local name = type(information) == "table" and NotSecret(information.name) or nil
    return type(name) == "string" and name ~= "" and name or nil
end

-- My position on map `mapID` as fractions (0..1, the map's own coordinates), or nil (instances, hidden, another map).
---@param mapID integer|nil
---@return number|nil x
---@return number|nil y
function Api.PlayerMapPosition(mapID)
    local mapApi = rawget(_G, "C_Map")
    if type(mapID) ~= "number" or not (mapApi and mapApi.GetPlayerMapPosition) then return nil end
    local ok, position = pcall(mapApi.GetPlayerMapPosition, mapID, "player")
    if not ok or type(position) ~= "table" then return nil end
    local okXY, x, y = pcall(function() return position:GetXY() end)
    x, y = okXY and NotSecret(x) or nil, okXY and NotSecret(y) or nil
    if type(x) ~= "number" or type(y) ~= "number" or x <= 0 or y <= 0 or x >= 1 or y >= 1 then return nil end
    return x, y
end

-- Opens the world map on `mapID` and puts the game's map pin at (x, y) (fractions), tracked on screen where the client
-- can. Returns whether the pin was set and whether the map opened (each step is tried on its own).
---@param mapID integer
---@param x number
---@param y number
---@return boolean pinned
---@return boolean opened
function Api.ShowOnMap(mapID, x, y)
    local mapApi, point, superTrack = rawget(_G, "C_Map"), rawget(_G, "UiMapPoint"), rawget(_G, "C_SuperTrack")
    local pinned = false
    if mapApi and mapApi.SetUserWaypoint and point and point.CreateFromCoordinates then
        local allowed = true
        if mapApi.CanSetUserWaypointOnMap then
            local okAllowed, answer = pcall(mapApi.CanSetUserWaypointOnMap, mapID)
            allowed = okAllowed and answer and true or false
        end
        if allowed then
            local okPoint, mapPoint = pcall(point.CreateFromCoordinates, mapID, x, y)
            pinned = okPoint and mapPoint ~= nil and pcall(mapApi.SetUserWaypoint, mapPoint) or false
            if pinned and superTrack and superTrack.SetSuperTrackedUserWaypoint then pcall(superTrack.SetSuperTrackedUserWaypoint, true) end
        end
    end
    local opened = false
    local openMap = rawget(_G, "OpenWorldMap")
    if type(openMap) == "function" then opened = pcall(openMap, mapID) end
    if not opened then
        local frame = rawget(_G, "WorldMapFrame")
        if type(frame) == "table" and frame.SetMapID then
            opened = pcall(function()
                if not frame:IsShown() and rawget(_G, "ToggleWorldMap") then ToggleWorldMap() end
                frame:SetMapID(mapID)
            end)
        end
    end
    return pinned, opened
end

-- The instance type ("party", "raid", "none", ...) for the journal, or nil when the client does not say.
---@return string|nil
function Api.InInstance()
    if not IsInInstance then return nil end
    local ok, inside, kind = pcall(IsInInstance)
    if not ok then return nil end
    return NotSecret(kind) or (NotSecret(inside) and "yes") or nil
end

-- True inside a dungeon or raid, where the client hides what AZEcaught reads from enemies.
---@return boolean
function Api.InDungeon()
    local kind = Api.InInstance()
    return kind == "party" or kind == "raid"
end

-- `text` in the red message line at the top of the screen (the client's error frame).
---@param text string
function Api.ShowOverlay(text)
    if UIErrorsFrame and UIErrorsFrame.AddMessage then pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, text, 1, 0.3, 0.3) end
end

-- The nameplate frame of a unit token, or nil.
---@param unit string
---@return table|nil
function Api.NamePlateFor(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    return ok and NotSecret(plate) or nil
end

-- True when `unit` (a nameplate token) is my current target.
---@param unit any
---@return boolean
function Api.UnitIsTarget(unit)
    return type(unit) == "string" and read(UnitIsUnit, unit, "target") and true or false
end

-- What the client tells about a player unit for the duel button: { isPlayer, name (canonical "Name-Realm"), isMe,
-- friendly, inCombat, connected, inRange }. Every read is guarded (a secret or missing value is nil). The range read
-- (CheckInteractDistance, ~28 yd) is only made when `meInCombat` is false: in combat the client blocks it.
---@param unit string
---@param meInCombat boolean
---@return table facts `exactName`: the same player as an outsider's key (Utility.ExactName), `guild`: their guild name ("" = none
--- or not known yet), `inMyGuild`: the client's own word for it (nil: it does not say)
function Api.PlayerFacts(unit, meInCombat)
    local facts = { isPlayer = read(UnitIsPlayer, unit) and true or false }
    if not facts.isPlayer then return facts end
    local name, realm = nil, nil
    if UnitName then
        local ok, first, second = pcall(UnitName, unit)
        if ok then name, realm = NotSecret(first), NotSecret(second) end
    end
    if type(name) == "string" and name ~= "" then
        local full = (type(realm) == "string" and realm ~= "") and (name .. "-" .. realm) or name
        facts.name = addon.Utility.CanonicalName(full)
        facts.exactName = Api.ExactUnitName(name, realm)
    end
    facts.guild = Api.GuildName(unit) or ""
    local inMyGuild = read(UnitIsInMyGuild, unit)
    if inMyGuild ~= nil then facts.inMyGuild = inMyGuild and true or false end
    facts.isMe = read(UnitIsUnit, unit, "player") and true or false
    facts.friendly = read(UnitIsFriend, "player", unit) and true or false
    facts.inCombat = read(UnitAffectingCombat, unit) and true or false
    local connected = read(UnitIsConnected, unit)
    facts.connected = connected ~= nil and (connected and true or false) or nil
    if not meInCombat then
        local inRange = read(CheckInteractDistance, unit, 4)
        facts.inRange = inRange ~= nil and (inRange and true or false) or nil
    end
    return facts
end

-- Whether group member `name` (canonical "Name-Realm") is in combat: true or false, nil when they are not in my party
-- or raid or the client hides it.
---@param name string
---@param isExact? boolean `name` is an outsider's key (Utility.ExactName)
---@return boolean|nil
function Api.GroupMemberInCombat(name, isExact)
    if type(name) ~= "string" then return nil end
    local count = tonumber(read(GetNumGroupMembers)) or 0
    if count <= 0 then return nil end
    local prefix, last = "party", math.min(count - 1, 4)
    if read(IsInRaid) then prefix, last = "raid", math.min(count, 40) end
    for index = 1, last do
        local unit = prefix .. index
        local facts = Api.PlayerFacts(unit, true)
        if (isExact and facts.exactName or not isExact and facts.name) == name then
            local inCombat = read(UnitAffectingCombat, unit)
            if inCombat == nil then return nil end
            return inCombat and true or false
        end
    end
    return nil
end

-- The player's target frame (the default UI's TargetFrame), or nil when this client has none.
---@return table|nil
function Api.TargetFrameAnchor()
    local frame = _G.TargetFrame
    if type(frame) == "table" and frame.GetObjectType then return frame end
    return nil
end

------------------------------------------------------------------ the catch dump (debugging)

-- One value for the dump: the value as text, "secret" (hidden by the client), "missing" (no such function on this
-- client), "error" (it raised), "nil". Several return values are joined with "/".
---@param func function|nil
---@param ... any
---@return string
local function dumpValue(func, ...)
    if type(func) ~= "function" then return "missing" end
    local results = { pcall(func, ...) }
    if not results[1] then return "error" end
    local isSecret = rawget(_G, "issecretvalue")
    local parts = {}
    for index = 2, math.max(2, table.maxn(results)) do
        local value = results[index]
        if isSecret and isSecret(value) then parts[#parts + 1] = "secret"
        else parts[#parts + 1] = value == nil and "nil" or tostring(value) end
    end
    while #parts > 1 and parts[#parts] == "nil" do parts[#parts] = nil end
    return table.concat(parts, "/")
end

local STAT_NAMES = { "strength", "agility", "stamina", "intellect", "spirit" }

-- Every other way this client might tell WHO a unit is (dungeons hide UnitGUID, UnitName and the health). Each value as
-- dumpValue text ("secret", "missing", "error", "nil" or the value). Read-only; nothing here is stored.
---@param unit string
---@return table<string, string>
function Api.IdentityProbe(unit)
    local G = _G
    local probe = { unit = unit }
    local function try(key, func, ...) probe[key] = dumpValue(func, ...) end
    try("UnitGUID", G.UnitGUID, unit)
    try("UnitName", G.UnitName, unit)
    try("UnitNameUnmodified", G.UnitNameUnmodified, unit)
    try("GetUnitName", G.GetUnitName, unit, false)
    try("UnitFullName", G.UnitFullName, unit)
    try("UnitCreatureType", G.UnitCreatureType, unit)
    try("UnitCreatureFamily", G.UnitCreatureFamily, unit)
    try("UnitHealthPercent", G.UnitHealthPercent, unit)
    try("UnitIsUnit target", G.UnitIsUnit, unit, "target")
    try("UnitSelectionType", G.UnitSelectionType, unit)
    try("UnitIsQuestBoss", G.UnitIsQuestBoss, unit)
    try("UnitClassBase", G.UnitClassBase, unit)
    local secrets = rawget(G, "C_Secrets")
    try("C_Secrets.ShouldUnitIdentityBeSecret", secrets and secrets.ShouldUnitIdentityBeSecret, unit)
    try("C_Secrets.ShouldUnitHealthMaxBeSecret", secrets and secrets.ShouldUnitHealthMaxBeSecret, unit)
    -- the tooltip data the client builds for the unit
    local tooltipInfo = rawget(G, "C_TooltipInfo")
    local okTooltip, data = pcall(function() return tooltipInfo and tooltipInfo.GetUnit and tooltipInfo.GetUnit(unit) end)
    if not okTooltip then probe["tooltip"] = "error"
    elseif type(data) ~= "table" then probe["tooltip"] = tooltipInfo and "nil" or "missing"
    else
        probe["tooltip.guid"] = dumpValue(function() return data.guid end)
        for index = 1, 4 do
            local line = type(data.lines) == "table" and data.lines[index]
            if line then probe["tooltip.line" .. index] = dumpValue(function() return line.leftText end) end
        end
    end
    -- the model the client renders for the unit
    local okModel, model = pcall(G.CreateFrame, "PlayerModel", nil, G.UIParent)
    if okModel and model then
        pcall(model.SetSize, model, 1, 1)
        pcall(model.SetUnit, model, unit)
        try("model.GetModelFileID", model.GetModelFileID, model)
        try("model.GetDisplayInfo", model.GetDisplayInfo, model)
        try("model.GetCreatureDisplayID", model.GetCreatureDisplayID, model)
        pcall(model.ClearModel, model); pcall(model.Hide, model)
    else
        probe["model"] = "error"
    end
    -- the client's own nameplate text
    local plate = Api.NamePlateFor(unit)
    local okFrame, unitFrame = pcall(function() return plate and plate.UnitFrame end)
    if not okFrame then unitFrame = nil; probe["nameplate.UnitFrame"] = "error" end
    probe["nameplate"] = plate and "yes" or "nil"
    if unitFrame then
        try("nameplate.name", unitFrame.name and unitFrame.name.GetText, unitFrame.name)
        probe["nameplate.unitField"] = dumpValue(function() return unitFrame.unit end)
    end
    return probe
end

local genderModels -- hidden PlayerModels of the gender probe: [1] SetUnit(unit), [2] SetCreature(npc)

-- What this client tells about the gender and model of `unit` (`/ggd caught gender`): UnitSex, and the model file and
-- display id of the unit's own model (SetUnit) next to the model the npc id loads (SetCreature, which picks a display
-- by itself). Models load asynchronously, so `Api.GenderProbeReread` reads the two models again later. Each value as
-- dumpValue text. Read-only; nothing here is stored.
---@param unit string
---@return table<string, string>
function Api.GenderProbe(unit)
    local G = _G
    local probe = { unit = unit }
    probe.UnitSex = dumpValue(G.UnitSex, unit)
    probe.UnitRace = dumpValue(G.UnitRace, unit)
    local guid = Api.UnitGuid(unit)
    local npcID = guid and addon.AzeCaught.NpcIDFromGuid(guid)
    probe.npc = tostring(npcID or "nil")
    if not genderModels then
        genderModels = {}
        for index = 1, 2 do
            local ok, model = pcall(G.CreateFrame, "PlayerModel", nil, G.UIParent)
            if not ok or not model then probe.model = "error" return probe end
            pcall(model.SetSize, model, 1, 1)
            pcall(model.SetPoint, model, "TOPLEFT", G.UIParent, "BOTTOMRIGHT", 10, -10)
            genderModels[index] = model
        end
    end
    local unitModel, creatureModel = genderModels[1], genderModels[2]
    pcall(unitModel.ClearModel, unitModel); pcall(creatureModel.ClearModel, creatureModel)
    probe["SetUnit"] = dumpValue(unitModel.SetUnit, unitModel, unit)
    probe["SetCreature"] = npcID and dumpValue(creatureModel.SetCreature, creatureModel, npcID) or "no npc id"
    return Api.GenderProbeReread(probe)
end

-- Reads the probe's two models again into `probe` (they finish loading a moment after SetUnit / SetCreature).
---@param probe table<string, string>
---@return table<string, string>
function Api.GenderProbeReread(probe)
    if not genderModels then return probe end
    local unitModel, creatureModel = genderModels[1], genderModels[2]
    probe["unit.file"] = dumpValue(unitModel.GetModelFileID, unitModel)
    probe["unit.display"] = dumpValue(unitModel.GetDisplayInfo, unitModel)
    probe["npc.file"] = dumpValue(creatureModel.GetModelFileID, creatureModel)
    probe["npc.display"] = dumpValue(creatureModel.GetDisplayInfo, creatureModel)
    return probe
end

-- Everything an addon can read about `unit`, as text, for the journal (`/gg caught dump`, and logged on every catch).
-- Player-only functions (UnitStat, UnitArmor) are tried too, so the log shows what this client gives for an NPC.
---@param unit string
---@return table<string, string>
function Api.UnitDump(unit)
    local G = _G
    local dump = { unit = unit }
    local guid = Api.UnitGuid(unit)
    dump.guid = guid or dumpValue(G.UnitGUID, unit)
    dump.npc = tostring(guid and addon.AzeCaught.NpcIDFromGuid(guid) or "nil")
    local reads = {
        exists = { G.UnitExists, unit }, name = { G.UnitName, unit }, level = { G.UnitLevel, unit },
        effectiveLevel = { G.UnitEffectiveLevel, unit }, classification = { G.UnitClassification, unit },
        creatureType = { G.UnitCreatureType, unit }, family = { G.UnitCreatureFamily, unit }, race = { G.UnitRace, unit },
        sex = { G.UnitSex, unit }, faction = { G.UnitFactionGroup, unit }, reaction = { G.UnitReaction, "player", unit },
        class = { G.UnitClass, unit }, health = { G.UnitHealth, unit }, healthMax = { G.UnitHealthMax, unit },
        powerType = { G.UnitPowerType, unit }, power = { G.UnitPower, unit }, powerMax = { G.UnitPowerMax, unit },
        canAttack = { G.UnitCanAttack, "player", unit }, isEnemy = { G.UnitIsEnemy, "player", unit },
        isDead = { G.UnitIsDead, unit }, inCombat = { G.UnitAffectingCombat, unit },
        threat = { G.UnitThreatSituation, "player", unit }, tapDenied = { G.UnitIsTapDenied, unit },
        isPlayer = { G.UnitIsPlayer, unit }, isBoss = { G.UnitIsBossMob, unit }, questBoss = { G.UnitIsQuestBoss, unit },
        armor = { G.UnitArmor, unit }, attackPower = { G.UnitAttackPower, unit }, damage = { G.UnitDamage, unit },
        attackSpeed = { G.UnitAttackSpeed, unit }, resistance = { G.UnitResistance, unit, 1 },
        zone = { G.GetRealZoneText }, subZone = { G.GetSubZoneText }, playerLevel = { G.UnitLevel, "player" },
    }
    for key, call in pairs(reads) do dump[key] = dumpValue(call[1], unpack(call, 2)) end
    for index, statName in ipairs(STAT_NAMES) do dump[statName] = dumpValue(G.UnitStat, unit, index) end
    local mapApi = G.C_Map
    dump.mapID = dumpValue(mapApi and mapApi.GetBestMapForUnit, "player")
    return dump
end

-- The stats AZEcaught keeps for an NPC: creature type (id or localized name), beast family, maximum
-- health, power type and maximum, gender. Hidden (secret) or missing values are left out; never raises.
---@param unit string
---@return NpcStats
function Api.UnitStats(unit)
    local G = _G
    local function first(func, ...)
        if type(func) ~= "function" then return nil end
        local results = { pcall(func, ...) }
        if not results[1] then return nil end
        return NotSecret(results[2]), NotSecret(results[3])
    end
    local typeName, typeID = first(G.UnitCreatureType, unit)
    local powerType = first(G.UnitPowerType, unit)
    local stats = {
        typeName = type(typeName) == "string" and typeName or nil,
        type = addon.AzeCaught.CreatureTypeID(typeID, typeName),
        family = (function() local family = first(G.UnitCreatureFamily, unit) return type(family) == "string" and family or nil end)(),
        hp = (function() local value = first(G.UnitHealthMax, unit) return type(value) == "number" and value or nil end)(),
        power = type(powerType) == "number" and powerType or nil,
        powerMax = (function() local value = first(G.UnitPowerMax, unit) return type(value) == "number" and value or nil end)(),
        sex = (function() local value = first(G.UnitSex, unit) return type(value) == "number" and value or nil end)(),
        -- the class token (WARRIOR: melee, PALADIN/MAGE: casters), for the creature library only (not stored with the NPC)
        classBase = (function() local _, token = first(G.UnitClass, unit) return type(token) == "string" and token or nil end)(),
    }
    return stats
end

------------------------------------------------------------------ challenges

-- A yes/no read: true/false (a plain nil is false on this client), nil when the client hides it or the call raised,
-- false when the function is missing.
---@param name string a global function name
---@param ... any
---@return boolean|nil
local function flag(name, ...)
    local func = rawget(_G, name)
    if type(func) ~= "function" then return false end
    local ok, value = pcall(func, ...)
    if not ok then return nil end
    local isSecret = rawget(_G, "issecretvalue")
    if isSecret and isSecret(value) then return nil end
    return value and true or false
end

-- True in a party, raid, instance or follower group. An unknown answer counts as grouped (nothing counts then).
---@return boolean
function Api.IsGrouped()
    local home, instance = rawget(_G, "LE_PARTY_CATEGORY_HOME"), rawget(_G, "LE_PARTY_CATEGORY_INSTANCE")
    if not home and not instance then return flag("IsInGroup") ~= false end
    for _, category in ipairs({ home, instance }) do
        if flag("IsInGroup", category) ~= false then return true end
    end
    return false
end

-- My world position in yards (x, y) and the instance map id, or nil inside instances and when the client hides it.
---@return number|nil x
---@return number|nil y
---@return integer|nil mapID
function Api.PlayerPosition()
    local kind = Api.InInstance()
    if kind ~= nil and kind ~= "none" or not UnitPosition then return nil end
    local ok, y, x, _, mapID = pcall(UnitPosition, "player")
    if not ok then return nil end
    x, y, mapID = NotSecret(x), NotSecret(y), NotSecret(mapID)
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    return x, y, type(mapID) == "number" and mapID or nil
end

-- What GetInstanceInfo tells: name (localized), kind ("party", "raid", "none", ...), the instance map id, the
-- difficulty id and the LFG dungeon id; a hidden or missing value is nil. nil without the API.
---@return { name?: string, kind?: string, id?: integer, difficulty?: integer, lfg?: integer }|nil
function Api.InstanceInfo()
    if not GetInstanceInfo then return nil end
    local ok, name, kind, difficulty, _, _, _, _, id, _, lfg = pcall(GetInstanceInfo)
    if not ok then return nil end
    local function number(value)
        value = NotSecret(value)
        return type(value) == "number" and value or nil
    end
    name, kind = NotSecret(name), NotSecret(kind)
    return { name = type(name) == "string" and name or nil, kind = type(kind) == "string" and kind or nil,
        id = number(id), difficulty = number(difficulty), lfg = number(lfg) }
end

-- The dungeon entrance pins the client knows on uiMap `mapID` (C_EncounterJournal): { name, journal (journal
-- instance id), x, y (map fractions) } each; nil when the client has no such API or it raised.
---@param mapID integer|nil
---@return { name?: string, journal?: integer, x?: number, y?: number }[]|nil
function Api.DungeonEntrances(mapID)
    local journal = rawget(_G, "C_EncounterJournal")
    if type(mapID) ~= "number" or not (journal and journal.GetDungeonEntrancesForMap) then return nil end
    local ok, entrances = pcall(journal.GetDungeonEntrancesForMap, mapID)
    if not ok or type(entrances) ~= "table" then return nil end
    local list = {}
    for _, entrance in ipairs(entrances) do
        if type(entrance) == "table" then
            local x, y
            if type(entrance.position) == "table" then
                local okXY, readX, readY = pcall(function() return entrance.position:GetXY() end)
                if okXY then x, y = NotSecret(readX), NotSecret(readY) end
            end
            local name, id = NotSecret(entrance.name), NotSecret(entrance.journalInstanceID)
            list[#list + 1] = { name = type(name) == "string" and name or nil, journal = type(id) == "number" and id or nil,
                x = type(x) == "number" and x or nil, y = type(y) == "number" and y or nil }
        end
    end
    return list
end

-- The zone and subzone names the client shows (localized: for probes and chat, never as a key), nil when hidden.
---@return string|nil zone
---@return string|nil subzone
function Api.ZoneTexts()
    local zone, subzone = read(rawget(_G, "GetRealZoneText")), read(rawget(_G, "GetSubZoneText"))
    return type(zone) == "string" and zone ~= "" and zone or nil, type(subzone) == "string" and subzone ~= "" and subzone or nil
end

-- The facts Dungeons.Inside and /ggd dungeon need: the instance, my world position, my uiMap, combat.
---@return DungeonFacts
function Api.DungeonFacts()
    local information = Api.InstanceInfo()
    local x, y, continent = Api.PlayerPosition()
    return { instance = { kind = Api.InInstance() or (information and information.kind), id = information and information.id },
        position = x and { x = x, y = y, continent = continent } or nil, map = Api.PlayerMapID(), combat = Api.InCombat() }
end

-- Whether I move on foot (not mounted, on a taxi, in a vehicle, flying, swimming, dead or a ghost) or swim (swimming
-- and none of the others). An unreadable state counts as neither; a missing function counts as not in that state.
---@return { onFoot: boolean, swimming: boolean }
function Api.MovementState()
    for _, check in ipairs({ { "IsMounted" }, { "UnitOnTaxi", "player" }, { "UnitInVehicle", "player" }, { "IsFlying" },
        { "UnitIsDeadOrGhost", "player" } }) do
        if flag(check[1], check[2]) ~= false then return { onFoot = false, swimming = false } end
    end
    local swimming = flag("IsSwimming")
    return { onFoot = swimming == false, swimming = swimming == true }
end

-- Whether the open loot window holds a fishing catch. An unreadable or missing answer is no.
---@return boolean
function Api.IsFishingLoot() return flag("IsFishingLoot") == true end

-- An NPC unit for a companion duel ("target", or "npc" in a dialog window): npc id, name, level (a hidden "??" level
-- counts as mine + 10 and sets `hidden`), classification, its stats, its look and the map I am on. nil for a player,
-- a pet, an object or no unit.
---@param unit string
---@return DialogNpc|nil
function Api.NpcInfo(unit)
    local npc = Api.NpcID(unit)
    if not npc then return nil end
    local snapshot = Api.UnitSnapshot(unit)
    if not snapshot then return nil end
    local mapApi = rawget(_G, "C_Map")
    local okMap, map = false, nil
    if mapApi and mapApi.GetBestMapForUnit then okMap, map = pcall(mapApi.GetBestMapForUnit, "player") end
    -- its look, through the hidden capture model (Catcher.CaptureDisplay; nil when the client gives none)
    local okDisplay, display = pcall(addon.Catcher.CaptureDisplay, unit)
    map = okMap and NotSecret(map) or 0
    -- where it stands: my own position on the map (the duel icon needs me within about 28 yards)
    local x, y = Api.PlayerMapPosition(type(map) == "number" and map or nil)
    return addon.NpcDuels.Clean({ npc = npc, name = snapshot.name, level = snapshot.level or Api.PlayerLevel(),
        hidden = snapshot.hiddenLevel, classification = snapshot.classification, map = map,
        display = okDisplay and display or nil, x = x, y = y, stats = Api.UnitStats(unit) })
end

-- The options of the open NPC dialog: { icon, id } each (a hidden value reads nil); empty without a dialog or API.
---@return { icon?: integer, id?: integer }[]
function Api.GossipOptions()
    local gossip = rawget(_G, "C_GossipInfo")
    if not (gossip and gossip.GetOptions) then return {} end
    local ok, options = pcall(gossip.GetOptions)
    if not ok or type(options) ~= "table" then return {} end
    local list = {}
    for _, option in ipairs(options) do
        if type(option) == "table" then
            list[#list + 1] = { icon = NotSecret(option.icon), id = NotSecret(option.gossipOptionID) }
        end
    end
    return list
end

-- What the duel icon needs about my target beyond NpcInfo: its npc id, whether I can attack it (nil: unknown), dead,
-- in combat, and in range (~28 yd, CheckInteractDistance; only read when `meInCombat` is false, the client blocks it).
---@param meInCombat boolean
---@return { npc?: integer, hostile?: boolean, dead?: boolean, inCombat?: boolean, inRange?: boolean }
function Api.TargetNpcFacts(meInCombat)
    local npc = Api.NpcID("target")
    if not npc or read(UnitIsPlayer, "target") then return {} end
    local facts = { npc = npc, dead = Api.IsDead("target") and true or false,
        inCombat = read(UnitAffectingCombat, "target") and true or false }
    if UnitCanAttack then
        local ok, answer = pcall(UnitCanAttack, "player", "target")
        if ok and NotSecret(answer) == answer then facts.hostile = answer and true or false end
    end
    if not meInCombat then
        local inRange = read(CheckInteractDistance, "target", 4)
        facts.inRange = inRange ~= nil and (inRange and true or false) or nil
    end
    return facts
end

-- Calls `callback(token, target, source)` after every emote I do (slash emotes like /kiss and the emote menu): through
-- the global DoEmote and through C_ChatInfo.PerformEmote (newer clients send slash emotes there; DoEmote may only be an
-- alias). `source` names the function. Returns the names of the functions hooked (empty without hooksecurefunc).
---@param callback fun(token: any, target: any, source: string)
---@return string[]
function Api.HookEmote(callback)
    local hooked = {}
    local hook = rawget(_G, "hooksecurefunc")
    if type(hook) ~= "function" then return hooked end
    if type(rawget(_G, "DoEmote")) == "function"
        and pcall(hook, "DoEmote", function(token, target) callback(token, target, "DoEmote") end) then
        hooked[#hooked + 1] = "DoEmote"
    end
    local chatInfo = rawget(_G, "C_ChatInfo")
    if type(chatInfo) == "table" and type(chatInfo.PerformEmote) == "function"
        and pcall(hook, chatInfo, "PerformEmote", function(token, target) callback(token, target, "C_ChatInfo.PerformEmote") end) then
        hooked[#hooked + 1] = "C_ChatInfo.PerformEmote"
    end
    return hooked
end

-- Calls `callback` after each JumpOrAscendStart (the jump key; in water it ascends). Returns true when hooked, false
-- when the function or hooksecurefunc is missing or the hook was refused.
---@param callback fun()
---@return boolean
function Api.HookJump(callback)
    local hook = rawget(_G, "hooksecurefunc")
    if type(hook) ~= "function" or type(rawget(_G, "JumpOrAscendStart")) ~= "function" then return false end
    return (pcall(hook, "JumpOrAscendStart", function() callback() end))
end

-- The NPC id of a creature or vehicle unit (players, pets and objects: nil).
---@param unit string
---@return integer|nil
function Api.NpcID(unit)
    local guid = Api.UnitGuid(unit)
    if not guid or not (guid:match("^Creature%-") or guid:match("^Vehicle%-")) then return nil end
    return addon.AzeCaught.NpcIDFromGuid(guid)
end

-- True in combat (an unknown answer counts as in combat).
---@return boolean
function Api.InCombat() return flag("InCombatLockdown") ~= false end

-- One line to guild chat, refused in combat. Returns true when it was handed to the client.
---@param text string
---@return boolean
function Api.SendGuildChat(text)
    if Api.InCombat() or not SendChatMessage then return false end
    return (pcall(SendChatMessage, text, "GUILD"))
end
------------------------------------------------------------------ players outside my guild, the hidden chat channel

-- The key of a player from both values of UnitName: on this client the second value is the surname, unless it is a
-- spelling of my realm. Never completed from the guild roster (a stranger may share a member's first name).
---@param firstName string
---@param second any
---@return string|nil
function Api.ExactUnitName(firstName, second)
    if type(second) == "string" and second ~= "" and not addon.Utility.IsRealmSpelling(second) then
        return addon.Utility.ExactName(firstName .. " " .. second)
    end
    return addon.Utility.ExactName(firstName)
end

-- The guild name of a unit ("player" for mine), or nil without one, or while the client does not know it.
---@param unit string
---@return string|nil
function Api.GuildName(unit)
    local name = read(GetGuildInfo, unit)
    return type(name) == "string" and name ~= "" and name or nil
end

-- The guild name of a player I can see right now (target, mouseover, group, nameplates), or nil.
---@param exactName string
---@return string|nil
function Api.GuildOfPlayer(exactName)
    local function guildIf(unit)
        if read(UnitExists, unit) ~= true or read(UnitIsPlayer, unit) ~= true then return nil end
        local firstName, second = UnitName(unit)
        firstName, second = NotSecret(firstName), NotSecret(second)
        if type(firstName) ~= "string" or Api.ExactUnitName(firstName, second) ~= exactName then return nil end
        return Api.GuildName(unit)
    end
    for _, unit in ipairs({ "target", "mouseover", "party1", "party2", "party3", "party4" }) do
        local guild = guildIf(unit)
        if guild then return guild end
    end
    for index = 1, 40 do
        local guild = guildIf("nameplate" .. index)
        if guild then return guild end
    end
    return nil
end

-- Whether `name` is on my ignore list.
---@param name string
---@return boolean
function Api.IsIgnored(name)
    local list = rawget(_G, "C_FriendList")
    local check = type(list) == "table" and list.IsIgnored or rawget(_G, "IsIgnored")
    return read(check, addon.Utility.WhisperTarget(name) or name) == true
end

---@param prefix string
function Api.RegisterAddonPrefix(prefix)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, prefix) end
end

-- The number of a joined chat channel, or nil.
---@param name string
---@return integer|nil
function Api.ChannelNumber(name)
    local number = read(GetChannelName, name)
    return type(number) == "number" and number > 0 and number or nil
end

---@param name string
---@param password string
function Api.JoinChannel(name, password)
    local join = rawget(_G, "JoinTemporaryChannel") or rawget(_G, "JoinChannelByName")
    if join then pcall(join, name, password) end
end

---@param name string
function Api.LeaveChannel(name)
    if Api.ChannelNumber(name) and LeaveChannelByName then pcall(LeaveChannelByName, name) end
end

-- Takes a joined channel out of every chat window, so its joins and leaves are not shown.
---@param name string
function Api.HideChannel(name)
    local remove = rawget(_G, "ChatFrame_RemoveChannel")
    for index = 1, tonumber(rawget(_G, "NUM_CHAT_WINDOWS")) or 10 do
        local frame = _G["ChatFrame" .. index]
        if type(frame) == "table" then
            if remove then pcall(remove, frame, name)
            elseif type(frame.RemoveChannel) == "function" then pcall(frame.RemoveChannel, frame, name) end
        end
    end
end

local systemLineHandler, isFilterAdded

-- `handler(line)` sees every system line of the chat and returns true to hide it; nil ends that. A line the client
-- keeps secret is never looked at.
---@param handler (fun(line: string): boolean)|nil
function Api.FilterSystemLines(handler)
    systemLineHandler = handler
    local add = rawget(_G, "ChatFrame_AddMessageEventFilter")
    if not handler or isFilterAdded or not add then return end
    isFilterAdded = pcall(add, "CHAT_MSG_SYSTEM", function(_, _, line)
        line = NotSecret(line)
        if not systemLineHandler or type(line) ~= "string" then return false end
        local ok, isHidden = pcall(systemLineHandler, line)
        return ok and isHidden == true
    end)
end

-- Whether `line` is the client's "no player named ..." answer about `name`.
---@param line string
---@param name string
---@return boolean
function Api.IsPlayerNotFoundLine(line, name)
    local pattern = rawget(_G, "ERR_CHAT_PLAYER_NOT_FOUND_S")
    return type(pattern) == "string" and line == (pattern:gsub("%%s", function() return name end))
end
