-- The client probe: samples what the addon can read (Api) once a second and on combat events, files it per context
-- (Tally) into the SavedVariables, and offers a box to drop spells on.
local _, addon = ...

local Probe = {}
addon.Probe = Probe

Probe.DEFAULT_SECONDS = 120
Probe.MAX_SECONDS = 1800
local TICK_SECONDS = 1
local EVENT_GAP_SECONDS = 0.25
local MAX_TRACKED_SPELLS = 20
local SLOT_REFRESH_SECONDS = 5
local BOX_LINES = 6

local EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TOTEM_UPDATE", "SPELL_UPDATE_COOLDOWN",
    "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
    "ACTIONBAR_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_USABLE", "ACTIONBAR_UPDATE_STATE" }
-- the player's cast events, and where each carries its spell id
local CAST_EVENTS = { UNIT_SPELLCAST_SENT = 4, UNIT_SPELLCAST_START = 3, UNIT_SPELLCAST_SUCCEEDED = 3,
    UNIT_SPELLCAST_FAILED = 3, UNIT_SPELLCAST_INTERRUPTED = 3, UNIT_SPELLCAST_CHANNEL_START = 3 }
-- the target's cast events, and where each carries its spell id (0: it carries none)
local TARGET_CAST_EVENTS = { UNIT_SPELLCAST_START = 3, UNIT_SPELLCAST_STOP = 3, UNIT_SPELLCAST_FAILED = 3,
    UNIT_SPELLCAST_INTERRUPTED = 3, UNIT_SPELLCAST_SUCCEEDED = 3, UNIT_SPELLCAST_CHANNEL_START = 3,
    UNIT_SPELLCAST_CHANNEL_STOP = 3, UNIT_SPELLCAST_INTERRUPTIBLE = 0, UNIT_SPELLCAST_NOT_INTERRUPTIBLE = 0 }
-- which seen list of a run each kind of spell the sample reports goes to
local SEEN_LISTS = { buff = "seenBuffs", debuff = "seenDebuffs", group_debuff = "seenGroupDebuffs",
    group_dispellable = "seenGroupDebuffs", target_buff = "seenTargetBuffs", target_cast = "seenTargetCasts" }
local GLOW_EVENTS = { SPELL_ACTIVATION_OVERLAY_GLOW_SHOW = true, SPELL_ACTIVATION_OVERLAY_GLOW_HIDE = true }
local COMBAT_SOURCES = { "L", "A", "R" }   -- InCombatLockdown, UnitAffectingCombat, PLAYER_REGEN_* events

local running = { run = nil, ticker = nil, endsAt = 0, lastSample = 0, spellIds = {}, tracked = {}, slots = {},
    slotsRead = -math.huge, regenCombat = nil }
local eventFrame = CreateFrame("Frame")

---@return table probe <DB>.probe { runs, drops }
local function saved()
    local probe = addon.db.probe
    probe.runs = probe.runs or {}
    probe.drops = probe.drops or {}
    return probe
end

-- The context now, and the label of the three combat flags it was built from.
---@return string context
---@return string flagsLabel
local function currentContext()
    local lockdown, affecting = addon.Api.CombatFlags()
    local flags = { lockdown, affecting, running.regenCombat }
    local context = addon.Tally.Context(addon.Tally.AnyTrue(flags, #COMBAT_SOURCES), addon.Api.InInstance())
    return context, addon.Tally.FlagsLabel(COMBAT_SOURCES, flags)
end

---@param run table
---@param context string
---@return fun(check: string, status: string, detail: string|nil)
local function recorder(run, context)
    return function(check, status, detail)
        addon.Tally.Count(run, context, check, status)
        if status == "error" then addon.Tally.Error(run, check, detail)
        elseif detail then addon.Tally.Detail(run, context, check, detail) end
    end
end

local function seenIn(run)
    return function(kind, spellId, name)
        local key = SEEN_LISTS[kind] or "seenDebuffs"
        run[key] = run[key] or {}
        addon.Tally.Seen(run[key], spellId, name)
    end
end

local function sample()
    local run = running.run
    if not run then return end
    local now = addon.Api.Now()
    if now >= running.endsAt then Probe.Stop("time is up"); return end
    running.lastSample = now
    run.ran = now - run.started
    local context, flagsLabel = currentContext()
    addon.Tally.Count(run, context, "combat_flags", flagsLabel)
    if context:find("^idle") and now - running.slotsRead >= SLOT_REFRESH_SECONDS then
        running.slots, running.slotsRead = addon.Api.SpellSlots(), now
    end
    addon.Api.Sample(recorder(run, context), seenIn(run), running.spellIds, running.slots)
end

local function track(spellId)
    if running.tracked[spellId] or #running.spellIds >= MAX_TRACKED_SPELLS then return end
    running.tracked[spellId] = true
    running.spellIds[#running.spellIds + 1] = spellId
end

---@param event string
---@param spellIdArgument any
local function onCastEvent(event, spellIdArgument)
    local run = running.run
    local status, spellId, name = addon.Api.Cast(spellIdArgument)
    local context = currentContext()
    addon.Tally.Count(run, context, "event:" .. event, status)
    if event ~= "UNIT_SPELLCAST_SUCCEEDED" then return end
    addon.Tally.Count(run, context, "cast_id", status)
    addon.Tally.AddCast(run, { id = spellId, name = name, status = status, context = context,
        t = addon.Api.Now() - run.started })
    if spellId then track(spellId) end
end

-- A cast event of the target: whether its spell id is readable, and what the target's cast fields say right then.
---@param event string
local function onTargetCastEvent(event, ...)
    local run = running.run
    local context = currentContext()
    local position = TARGET_CAST_EVENTS[event]
    if position > 0 then
        local status, spellId, name = addon.Api.Cast((select(position, ...)))
        addon.Tally.Count(run, context, "target_event:" .. event, status)
        if spellId then seenIn(run)("target_cast", spellId, name) end
    else
        addon.Tally.Count(run, context, "target_event:" .. event, "ok")
    end
    addon.Api.SampleTargetCast(recorder(run, context), "target_cast_at_event")
end

local function onEvent(event, ...)
    local run = running.run
    if event == "PLAYER_REGEN_DISABLED" then running.regenCombat = true end
    if event == "PLAYER_REGEN_ENABLED" then running.regenCombat = false end
    if CAST_EVENTS[event] or TARGET_CAST_EVENTS[event] then
        local unit = ...
        if addon.Api.IsSecret(unit) then
            addon.Tally.Count(run, (currentContext()), "event_unit:" .. event, "secret")
        elseif unit == "target" then
            onTargetCastEvent(event, ...)
        elseif CAST_EVENTS[event] then
            if event == "UNIT_SPELLCAST_SENT" then
                addon.Tally.Count(run, (currentContext()), "sent_target", addon.Api.Status((select(2, ...))))
            end
            onCastEvent(event, (select(CAST_EVENTS[event], ...)))
        end
    elseif GLOW_EVENTS[event] then
        local status, spellId, name = addon.Api.Cast((...))
        addon.Tally.Count(run, (currentContext()), "event:" .. event, status)
        if spellId then addon.Tally.Seen(run.glows, spellId, name) end
    elseif event == "UNIT_AURA" then
        local context = currentContext()
        addon.Tally.Count(run, context, "event:UNIT_AURA", "ok")
        addon.Api.RecordAuraUpdate(recorder(run, context), select(2, ...))
    else
        addon.Tally.Count(run, (currentContext()), "event:" .. event, "ok")
    end
    if addon.Api.Now() - running.lastSample >= EVENT_GAP_SECONDS then sample() end
end

-- A probe that raises would stop seeing exactly the moments it is there for: every handler error is kept instead.
local function guarded(where, fn, ...)
    local ok, problem = pcall(fn, ...)
    if not ok and running.run then
        addon.Tally.Count(running.run, "probe", "handler", "error")
        addon.Tally.Error(running.run, "handler " .. where, problem)
    end
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if running.run then guarded(event, onEvent, event, ...) end
end)

-- Registering can be refused for an event this client reserves; the probe then runs without it, and the report
-- lists it.
local function listen(on)
    local refused = {}
    local function change(method, event, ...)
        local ok = pcall(eventFrame[method], eventFrame, event, ...)
        if not ok then refused[#refused + 1] = event end
    end
    for _, event in ipairs(EVENTS) do change(on and "RegisterEvent" or "UnregisterEvent", event) end
    local castUnits = {}
    for event in pairs(CAST_EVENTS) do castUnits[event] = { "player" } end
    for event in pairs(TARGET_CAST_EVENTS) do
        castUnits[event] = castUnits[event] or {}
        table.insert(castUnits[event], "target")
    end
    for event, units in pairs(castUnits) do
        if on then change("RegisterUnitEvent", event, unpack(units)) else change("UnregisterEvent", event) end
    end
    if on then change("RegisterUnitEvent", "UNIT_AURA", "player", "target") else change("UnregisterEvent", "UNIT_AURA") end
    return refused
end

---@return boolean
function Probe.IsRunning() return running.run ~= nil end

---@param seconds number|nil
function Probe.Start(seconds)
    if running.run then Probe.Stop("restarted") end
    seconds = math.max(5, math.min(Probe.MAX_SECONDS, math.floor(seconds or Probe.DEFAULT_SECONDS)))
    local now = addon.Api.Now()
    local run = addon.Tally.NewRun(now, seconds, addon.Api.ClientInfo())
    run.assisted = addon.Api.AssistedInfo()
    run.namespaces = addon.Api.Namespaces()
    addon.Tally.Keep(saved().runs, run)
    running.run, running.endsAt, running.lastSample = run, now + seconds, 0
    running.spellIds, running.tracked, running.slots, running.slotsRead = {}, {}, {}, -math.huge
    local lockdown, affecting = addon.Api.CombatFlags()
    running.regenCombat = (lockdown or affecting) and true or false
    for _, event in ipairs(listen(true)) do addon.Tally.Error(run, "register " .. event, "refused") end
    running.ticker = C_Timer.NewTicker(TICK_SECONDS, function() guarded("tick", sample) end)
    guarded("start", sample)
    addon.Print(("probe runs %d s: stay idle a bit, then fight and cast your spells. /%s probe stop | report")
        :format(seconds, addon.SLASH))
end

---@param reason string
function Probe.Stop(reason)
    if not running.run then addon.Print("no probe is running"); return end
    if running.ticker then running.ticker:Cancel() end
    listen(false)
    running.run, running.ticker = nil, nil
    addon.Print(("probe stopped (%s). /%s probe report"):format(reason, addon.SLASH))
end

function Probe.Report()
    local probe = saved()
    for _, line in ipairs(addon.Tally.ReportLines(probe.runs[#probe.runs], probe.drops)) do addon.Print(line) end
end

------------------------------------------------------------------ drop box
local box

local function refreshBox()
    local drops = saved().drops
    local lines = {}
    for index = math.max(1, #drops - BOX_LINES + 1), #drops do
        local drop = drops[index]
        lines[#lines + 1] = drop.id and (drop.id .. "  " .. (drop.name or "?")) or ("not a spell: " .. drop.raw)
    end
    box.list:SetText(#lines > 0 and table.concat(lines, "\n") or "(nothing dropped yet)")
end

local function takeFromCursor()
    local spellId, name, raw = addon.Api.CursorSpell()
    if raw == "none" then return end
    addon.Tally.AddDrop(saved().drops, { id = spellId, name = name, raw = raw })
    addon.Api.ClearCursor()
    addon.Print(spellId and ("dropped %d %s"):format(spellId, name or "?") or ("dropped something that is not a spell: " .. raw))
    refreshBox()
end

local function createBox()
    box = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    box:SetSize(320, 150)
    box:SetPoint("CENTER")
    box:SetFrameStrata("DIALOG")
    box:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    box:SetBackdropColor(0, 0, 0, 0.85)
    box:EnableMouse(true)
    box:SetMovable(true)
    box:RegisterForDrag("LeftButton")
    box:SetScript("OnDragStart", box.StartMoving)
    box:SetScript("OnDragStop", box.StopMovingOrSizing)
    box:SetScript("OnReceiveDrag", takeFromCursor)
    box:SetScript("OnMouseUp", takeFromCursor)

    local title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -10)
    title:SetText("Drop spells here (spellbook or action bar)")

    box.list = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box.list:SetPoint("TOPLEFT", 12, -32)
    box.list:SetPoint("BOTTOMRIGHT", -12, 10)
    box.list:SetJustifyH("LEFT")
    box.list:SetJustifyV("TOP")

    local close = CreateFrame("Button", nil, box, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
end

function Probe.ShowDropBox()
    if not box then createBox() end
    refreshBox()
    box:Show()
end
