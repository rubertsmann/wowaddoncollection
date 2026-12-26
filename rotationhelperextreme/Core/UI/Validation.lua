-- The validation panel: every rule's result with each check's value and where it came from, the recommendations and
-- your casts, and the recorded fights; can be paused, copied as text, and switched to a test mode with hidden buffs.
local _, addon = ...

local Validation = {}
addon.Validation = Validation

local MAX_REASON_LENGTH = 140
local HISTORY_LINES = 20
local panel
local view = "live"   -- or "fights"
local paused = false
local lastLines = {}

local function paint(state, text) return addon.Widgets.Paint(addon.Widgets.COLORS[state], text) end

local function spellName(names, spellId) return names[spellId] or addon.Api.SpellName(spellId) or tostring(spellId) end

local function queuePlace(evaluation, index)
    for place, entry in ipairs(evaluation.queue) do
        if entry.index == index then return place end
    end
end

---@return string[] lines
local function liveLines(latest, history)
    local W = addon.Widgets
    local out = {}
    if not latest then return { "Waiting for the first evaluation..." } end
    local evaluation, facts, profile = latest.evaluation, latest.facts, latest.profile
    local combat = facts.inCombat == nil and paint("unknown", "?") or (facts.inCombat and "yes" or "no")
    local auras = facts.hideAuras and paint("hidden", "hidden (TEST MODE: own timers)")
        or (facts.aurasReadable and paint("live", "readable") or paint("hidden", "hidden (own timers)"))
    out[#out + 1] = ("Profile: %s     In combat: %s     Buffs and debuffs: %s"):format(latest.profileName, combat, auras)
    local queue = {}
    for place, entry in ipairs(evaluation.queue) do
        queue[#queue + 1] = (place == 1 and "PRESS " or "") .. spellName(facts.names, entry.spell)
    end
    out[#out + 1] = "Queue: " .. (#queue > 0 and paint("pass", table.concat(queue, "  >  ")) or paint("off", "no rule passes"))
    out[#out + 1] = ""
    for index, rule in ipairs(profile.rules) do
        local result = evaluation.results[index]
        if not result then
            out[#out + 1] = ("%s  %d. %s"):format(paint("off", "[NEW]"), index, spellName(facts.names, rule.spell))
            break
        end
        local place = queuePlace(evaluation, index)
        local tag = place == 1 and "NOW" or (place and ("NEXT " .. place)) or result.state:upper()
        out[#out + 1] = ("%s  %d. %s  %s"):format(paint(result.state, "[" .. tag .. "]"), index,
            spellName(facts.names, rule.spell), paint("off", rule.match == "any" and "(any condition)" or ""))
        local implicit = rule.checkReady ~= false and 2 or 0
        for position, check in ipairs(result.checks) do
            local state = check.enabled and W.StateOf(check.value) or "off"
            local sentence
            if position > implicit then
                local condition = rule.conditions[position - implicit]
                sentence = (condition.negate and "unless " or "when ")
                    .. addon.Rules.Describe({ kind = condition.kind, spell = condition.spell, slot = condition.slot,
                        seconds = condition.seconds, dispel = condition.dispel,
                        combatTrust = condition.combatTrust }, rule.spell, function(id) return spellName(facts.names, id) end)
            else
                sentence = "needs " .. check.label
            end
            out[#out + 1] = ("      %s  %s   %s %s"):format(paint(state, state == "pass" and "ok  " or state),
                sentence, paint(state, "-> " .. check.detail), paint(check.source, "[" .. check.source .. "]"))
        end
    end
    out[#out + 1] = ""
    out[#out + 1] = "Recommendations and your casts (newest first)"
    for index = #history, math.max(1, #history - HISTORY_LINES + 1), -1 do
        local entry = history[index]
        if entry.shown then
            out[#out + 1] = ("  %s  shown  %s   %s"):format(entry.time, entry.shown,
                paint("off", entry.reason:sub(1, MAX_REASON_LENGTH)))
        else
            local verdict = entry.matched and paint("pass", "as recommended")
                or paint("hidden", "but " .. entry.expected .. " was shown")
            out[#out + 1] = ("  %s  cast   %s   %s"):format(entry.time, entry.cast, verdict)
        end
    end
    return out
end

---@return string[] lines
local function fightLines()
    local fights = addon.Store.Saved().fights
    local out = { "Recorded fights (newest first, the last " .. addon.Journal.MAX_FIGHTS .. " are kept)", "" }
    if #fights == 0 then
        out[#out + 1] = paint("off", "None yet: every fight is recorded from its start to its end.")
        return out
    end
    for index = #fights, 1, -1 do
        local fight = fights[index]
        local percent = fight.casts > 0 and fight.matched / fight.casts or 0
        local state = percent >= 0.8 and "pass" or (percent >= 0.5 and "unknown" or "fail")
        out[#out + 1] = paint(state, (index == #fights and "Last fight: " or "Fight: ") .. addon.Journal.Summary(fight))
        if index == #fights then
            for _, line in ipairs(addon.Journal.Lines(fight)) do
                local color = line:find("as recommended", 1, true) and "pass"
                    or (line:find(" was shown", 1, true) and "hidden") or (line:find("shown:", 1, true) and "live" or "off")
                out[#out + 1] = paint(color, line)
            end
            out[#out + 1] = ""
        end
    end
    return out
end

local function strip(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function showLines(lines)
    lastLines = lines
    panel.text:SetText(table.concat(lines, "\n"))
    panel.child:SetHeight(panel.text:GetStringHeight() + 10)
end

local function redraw()
    if not panel then return end
    panel.pauseButton:SetText(paused and "Resume" or "Pause")
    panel.viewButton:SetText(view == "live" and "Show fights" or "Show live")
    panel.testButton:SetText(addon.Main.HidesAuras() and "Test mode: ON" or "Test: hide buffs")
    panel.pausedText:SetShown(paused)
    if view == "fights" then showLines(fightLines()); return end
    if not paused then addon.Main.Refresh() end
    showLines(liveLines(addon.Main.Latest(), addon.Main.History()))
end

local function openCopy()
    if not panel.copy then
        local W = addon.Widgets
        local copy = W.Panel("Copy", 560, 420, "Copy the report: Ctrl+A, then Ctrl+C")
        copy:SetFrameStrata("FULLSCREEN_DIALOG")
        local scroll = CreateFrame("ScrollFrame", nil, copy, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 12, -32)
        scroll:SetPoint("BOTTOMRIGHT", -32, 12)
        copy.edit = CreateFrame("EditBox", nil, scroll)
        copy.edit:SetMultiLine(true)
        copy.edit:SetFontObject(ChatFontNormal)
        copy.edit:SetWidth(500)
        copy.edit:SetAutoFocus(false)
        copy.edit:SetScript("OnEscapePressed", function() copy:Hide() end)
        scroll:SetScrollChild(copy.edit)
        panel.copy = copy
    end
    local header = { ("Rotation Helper Extreme %s report, %s"):format(addon.VERSION, date("%Y-%m-%d %H:%M:%S")) }
    local text = table.concat(header, "\n") .. "\n" .. strip(table.concat(lastLines, "\n"))
    panel.copy.edit:SetText(text)
    panel.copy:Show()
    panel.copy.edit:SetFocus()
    panel.copy.edit:HighlightText()
end

local function create()
    local W = addon.Widgets
    panel = W.Panel("Validation", 680, 520, "Rotation Helper Extreme: validation")
    panel.pauseButton = W.Button(panel, "", 80, 22, function() paused = not paused; redraw() end)
    panel.pauseButton:SetPoint("TOPLEFT", 12, -30)
    panel.copyButton = W.Button(panel, "Copy report", 100, 22, openCopy)
    panel.copyButton:SetPoint("LEFT", panel.pauseButton, "RIGHT", 4, 0)
    panel.viewButton = W.Button(panel, "", 100, 22, function()
        view = view == "live" and "fights" or "live"; redraw()
    end)
    panel.viewButton:SetPoint("LEFT", panel.copyButton, "RIGHT", 4, 0)
    panel.testButton = W.Button(panel, "", 130, 22, function()
        addon.Main.SetHideAuras(not addon.Main.HidesAuras()); redraw()
    end)
    panel.testButton:SetPoint("LEFT", panel.viewButton, "RIGHT", 4, 0)
    panel.testButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Test mode")
        GameTooltip:AddLine("Treats buffs and debuffs as hidden outside combat too, as the client does in combat. "
            .. "Cast your buffs, switch this on and watch the checks change from [live] to [timer]: that is what "
            .. "the rotation sees during a fight.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    panel.testButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.pausedText = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    panel.pausedText:SetPoint("LEFT", panel.testButton, "RIGHT", 10, 0)
    panel.pausedText:SetText(paint("unknown", "PAUSED"))

    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -60)
    scroll:SetPoint("BOTTOMRIGHT", -32, 12)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(630, 10)
    scroll:SetScrollChild(child)
    panel.text = child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.text:SetPoint("TOPLEFT")
    panel.text:SetWidth(630)
    panel.text:SetJustifyH("LEFT")
    panel.child = child
    panel:SetScript("OnShow", redraw)
end

---@return boolean
function Validation.IsShown() return panel ~= nil and panel:IsShown() end

function Validation.Toggle()
    if not panel then create() end
    panel:SetShown(not panel:IsShown())
end

-- Opens the panel on the recorded fights.
function Validation.ShowFights()
    if not panel then create() end
    view = "fights"
    panel:Show()
    redraw()
end

---@param latest table Main.Latest()
---@param history table[]
function Validation.Update(latest, history)
    if not Validation.IsShown() or paused then return end
    if view == "fights" then return end
    showLines(liveLines(latest, history))
end
