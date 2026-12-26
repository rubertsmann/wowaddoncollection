-- Loads the settings, follows casts, target changes and combat, evaluates the active profile ten times a second and
-- records each fight (recommendations and casts) for the validation panel.
local _, addon = ...

local Main = {}
addon.Main = Main

local TICK_SECONDS = 0.1
local PANEL_SECONDS = 0.25
local MAX_HISTORY = 60

local tracker = addon.Tracker.New()
local history = {}
local regenCombat, lastTop
local sinceTick, sincePanels = 0, 0
local reportedErrors = {}
local fight
local hideAuras = false
local latest

local function topName(evaluation, facts)
    local top = evaluation.queue[1]
    return top and (facts.names[top.spell] or tostring(top.spell)) or nil
end

local function remember(entry)
    entry.time = date("%H:%M:%S")
    history[#history + 1] = entry
    if #history > MAX_HISTORY then table.remove(history, 1) end
end

local function tick()
    local profileName, profile = addon.Store.Active()
    local now = addon.Api.Now()
    local facts = addon.State.Facts(profile, tracker, now, regenCombat, hideAuras)
    local evaluation = addon.Rules.Evaluate(profile, facts)
    latest = { evaluation = evaluation, facts = facts, profileName = profileName, profile = profile }
    local name = topName(evaluation, facts)
    if name ~= lastTop then
        lastTop = name
        remember({ shown = name or "-", reason = addon.Rules.Reason(evaluation) })
    end
    if fight then addon.Journal.Recommend(fight, now, name) end
    addon.Display.Update(evaluation, facts)
    if sincePanels >= PANEL_SECONDS then
        sincePanels = 0
        addon.Validation.Update(latest, history)
        addon.Editor.UpdateStatus(evaluation, facts)
    end
end

-- An error in the 10 Hz loop is printed once per message instead of every tick.
local function guardedTick()
    local ok, problem = pcall(tick)
    if not ok and not reportedErrors[problem] then
        reportedErrors[problem] = true
        addon.Print("error: " .. tostring(problem))
    end
end

local function rotationNames()
    local names = {}
    if latest then for _, name in pairs(latest.facts.names) do names[name] = true end end
    return names
end

-- spell id -> the unit name the last UNIT_SPELLCAST_SENT named (false: the name was hidden)
local castTargets = {}

local function onCast(spellId)
    local status, id, name = addon.Api.Cast(spellId)
    if status ~= "ok" or not id or not name then return end
    local now = addon.Api.Now()
    addon.Tracker.Cast(tracker, name, now)
    local unitName = castTargets[id]
    castTargets[id] = nil
    if unitName == nil then unitName = addon.Api.UnitName("player") end   -- no unit named: cast on myself
    if unitName then addon.Tracker.CastOn(tracker, name, unitName, now) end
    local inRotation = rotationNames()[name] == true
    local matched
    if fight then matched = addon.Journal.Cast(fight, now, name, inRotation)
    elseif inRotation then matched = name == lastTop end
    if inRotation then remember({ cast = name, expected = lastTop or "-", matched = matched }) end
end

-- Evaluates now and updates every panel (after an edit, so the dots follow at once).
function Main.Refresh()
    if not addon.db then return end
    sincePanels = PANEL_SECONDS
    guardedTick()
end

---@return table|nil latest { evaluation, facts, profileName, profile }
function Main.Latest() return latest end

---@return table[] history
function Main.History() return history end

---@return boolean
function Main.HidesAuras() return hideAuras end

-- Test mode: treat buffs and debuffs as hidden outside combat too, to see the own-cast timers at work.
---@param hidden boolean
function Main.SetHideAuras(hidden) hideAuras = hidden and true or false end

local function anyPanelShown()
    return addon.Display.IsShown() or addon.Validation.IsShown() or addon.Editor.IsShown()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        local characterKey, classTag = addon.Api.Character()
        addon.db = addon.Store.Init(_G[addon.DB_NAME], characterKey, classTag)
        _G[addon.DB_NAME] = addon.db
        addon.Display.Init()
        addon.Minimap.Init()
        for _, name in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
            "UPDATE_BINDINGS", "ACTIONBAR_SLOT_CHANGED", "SPELLS_CHANGED" }) do pcall(self.RegisterEvent, self, name) end
        pcall(self.RegisterUnitEvent, self, "UNIT_SPELLCAST_SUCCEEDED", "player")
        pcall(self.RegisterUnitEvent, self, "UNIT_SPELLCAST_SENT", "player")
        self:SetScript("OnUpdate", function(_, elapsed)
            sinceTick, sincePanels = sinceTick + elapsed, sincePanels + elapsed
            if sinceTick < TICK_SECONDS then return end
            sinceTick = 0
            if fight or anyPanelShown() then guardedTick() end
        end)
    elseif event == "UNIT_SPELLCAST_SENT" then
        local _, target, _, spellId = ...
        local status, id = addon.Api.Cast(spellId)
        if status == "ok" and id then
            castTargets[id] = addon.Api.IsSecret(target) and false or addon.Api.PlainName(target)
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local _, _, spellId = ...
        onCast(spellId)
    elseif event == "PLAYER_TARGET_CHANGED" then
        addon.Tracker.TargetChanged(tracker, addon.Api.Now())
    elseif event == "PLAYER_REGEN_DISABLED" then
        regenCombat = true
        addon.Tracker.CombatStarted(tracker, addon.Api.Now())
        fight = addon.Journal.Start(addon.Store.Saved().fights, addon.Api.Now(), (addon.Store.Active()))
    elseif event == "PLAYER_REGEN_ENABLED" then
        regenCombat = false
        addon.Tracker.CombatStarted(tracker, nil)
        if fight then addon.Journal.Stop(fight, addon.Api.Now()) end
        fight = nil
    else
        addon.State.ForgetKeys()
    end
end)
