-- The rule editor: profiles, the rules in priority order (spells dropped from the spellbook or picked from the
-- catalogue) and each rule's conditions as plain sentences, with the live value next to every check.
local _, addon = ...

local Editor = {}
addon.Editor = Editor

local WIDTH, HEIGHT = 880, 560
local RULE_ROWS, RULE_HEIGHT = 14, 26
local CONDITION_ROWS, CONDITION_HEIGHT = 6, 50
local LEFT_WIDTH = 340
local RIGHT_WIDTH = WIDTH - LEFT_WIDTH - 40

local KIND_LABELS = { ready = "Spell ready", usable = "Spell usable", buff = "Buff on me", debuff = "Effect on target",
    totem = "Totem", combat = "In combat", target = "Attackable target", casting = "Target casting",
    groupdebuff = "Group effect type", targetbuff = "Target buff type", targetmybuff = "My buff on my target",
    focusmybuff = "My buff on my focus" }
local KIND_HELP = {
    ready = "The spell is off cooldown (the global cooldown counts as ready).",
    usable = "The spell can be cast now: enough mana, right form, and so on.",
    buff = "A buff on you, matched by name. Hidden in combat: then it comes from your own casts.",
    debuff = "An effect on your target, matched by name (a debuff or DoT you applied). Hidden in combat: then it "
        .. "comes from your own casts; a target change resets it.",
    totem = "A totem of an element is down (and has enough time left).",
    combat = "You are in combat.",
    target = "You have a target you can attack.",
    casting = "Your target is casting or channelling (whether it can be interrupted is hidden by the client).",
    groupdebuff = "You or a group member has an effect of this type (Poison, Disease, ...). Only readable out of "
        .. "combat: in combat the rule waits.",
    targetbuff = "Your target has a buff of this type (Magic: purgeable). Only readable out of combat: in combat "
        .. "the rule waits.",
}
local DISPEL_KINDS = { groupdebuff = true, targetbuff = true }
KIND_HELP.targetmybuff = "Your buff or heal over time (Riptide, ...) on your current target, e.g. the group member "
    .. "you have selected. Read live out of combat; in combat it follows your casts on that member by name."
KIND_HELP.focusmybuff = "Like \"my buff on my target\", for your focus."
local SPELL_KINDS = { ready = true, usable = true, buff = true, debuff = true, targetmybuff = true, focusmybuff = true }
-- aura kinds that are hidden in combat: they take "in a fight, believe it at most N s"
local TRUST_KINDS = { buff = true, debuff = true, targetmybuff = true, focusmybuff = true }
local SECONDS_KINDS = { buff = true, debuff = true, totem = true, targetmybuff = true, focusmybuff = true }
local SLOT_LABELS = { "Fire", "Earth", "Water", "Air" }

local panel
local selected = 1
local ruleOffset, conditionOffset = 0, 0

local function profile()
    local _, active = addon.Store.Active()
    return active
end

local function spellName(spellId)
    if not spellId then return "?" end
    return addon.Api.SpellName(spellId) or ("spell " .. spellId)
end

local function paint(state, text) return addon.Widgets.Paint(addon.Widgets.COLORS[state], text) end

local function selectedRule() return profile().rules[selected] end

-- The spell id on the cursor (dragged from the spellbook or a bar), cleared from the cursor once taken.
---@return number|nil
local function takeCursorSpell()
    local spellId = addon.Api.CursorSpell()
    if spellId then addon.Api.ClearCursor() end
    return spellId
end

local function tooltip(frame, title, text)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title)
        GameTooltip:AddLine(type(text) == "function" and text() or text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

------------------------------------------------------------------ refresh

local refresh

local function refreshHeader()
    panel.profileButton:SetText("Profile: " .. (addon.Store.Active()) .. "  v")
    panel.windowButton:SetText(addon.Display.IsShown() and "Hide window" or "Show window")
    panel.nextButton:SetText("Up next: " .. addon.Store.NextCount() .. "  v")
    panel.lockButton:SetText(addon.Display.IsLocked() and "Unlock window" or "Lock window")
end

local function refreshRules()
    local rules = profile().rules
    if selected > #rules then selected = #rules end
    if selected < 1 then selected = 1 end
    ruleOffset = math.max(0, math.min(ruleOffset, #rules - RULE_ROWS))
    local levels = addon.Rules.Levels(rules)
    for row = 1, RULE_ROWS do
        local line = panel.ruleLines[row]
        local index = row + ruleOffset
        local rule = rules[index]
        line.index = index
        if rule then
            line.check:SetChecked(rule.enabled ~= false)
            line.priority:SetText((rule.samePriority and index > 1 and "=" or "") .. levels[index])
            line.icon:SetTexture(addon.Api.SpellTexture(rule.spell))
            line.icon:SetDesaturated(rule.enabled == false)
            line.text:SetText(spellName(rule.spell))
            line.selected:SetShown(index == selected)
            line.up:SetEnabled(index > 1)
            line.down:SetEnabled(index < #rules)
            line:Show()
        else
            line:Hide()
        end
    end
    panel.emptyText:SetShown(#rules == 0)
end

local function targetText(condition, rule)
    if condition.kind == "totem" then return SLOT_LABELS[tonumber(condition.slot) or 4] or "?" end
    if DISPEL_KINDS[condition.kind] then return condition.dispel or "Magic" end
    if not condition.spell or condition.spell == rule.spell then return spellName(rule.spell) .. " (this)" end
    return spellName(condition.spell)
end

local function refreshConditions()
    local rule = selectedRule()
    panel.detail:SetShown(rule ~= nil)
    if not rule then return end
    panel.ruleIcon.texture:SetTexture(addon.Api.SpellTexture(rule.spell))
    panel.ruleName:SetText(("Priority %d: %s"):format(addon.Rules.Levels(profile().rules)[selected], spellName(rule.spell)))
    panel.readyCheck:SetChecked(rule.checkReady ~= false)
    panel.sameCheck:SetChecked(rule.samePriority == true)
    panel.sameCheck:SetEnabled(selected > 1)
    local shade = selected > 1 and 1 or 0.5
    panel.sameText:SetTextColor(shade, shade, shade)
    panel.readyText:SetText(("Only when %s is off cooldown and usable"):format(spellName(rule.spell)))
    panel.matchButton:SetText(rule.match == "any" and "Cast it when ANY of these is true" or "Cast it when ALL of these are true")
    local conditions = rule.conditions or {}
    conditionOffset = math.max(0, math.min(conditionOffset, #conditions - CONDITION_ROWS))
    for row = 1, CONDITION_ROWS do
        local line = panel.conditionLines[row]
        local index = row + conditionOffset
        local condition = conditions[index]
        line.index = index
        if condition then
            line.check:SetChecked(condition.enabled ~= false)
            line.negate:SetText(condition.negate and "unless" or "when")
            line.kind:SetText(KIND_LABELS[condition.kind] or condition.kind)
            local hasTarget = SPELL_KINDS[condition.kind] or condition.kind == "totem" or DISPEL_KINDS[condition.kind]
            line.target:SetShown(hasTarget == true)
            if hasTarget then line.target:SetText(targetText(condition, rule)) end
            local hasSeconds = SECONDS_KINDS[condition.kind] == true
            line.seconds:SetShown(hasSeconds)
            line.atLeast:SetShown(hasSeconds)
            line.unit:SetShown(hasSeconds)
            if hasSeconds and not line.seconds:HasFocus() then line.seconds:SetText(tostring(condition.seconds or 0)) end
            local hasTrust = TRUST_KINDS[condition.kind] == true
            line.trust:SetShown(hasTrust)
            line.trustLabel:SetShown(hasTrust)
            line.trustUnit:SetShown(hasTrust)
            line.info:SetWidth(RIGHT_WIDTH - 36 - (hasTrust and 150 or 0))
            if hasTrust and not line.trust:HasFocus() then line.trust:SetText(tostring(condition.combatTrust or 0)) end
            line.sentence = addon.Rules.Describe(condition, rule.spell, spellName)
            line.info:SetText(line.sentence)
            line.number:SetText(index .. ".")
            line:Show()
        else
            line:Hide()
        end
    end
    panel.noConditions:SetShown(#conditions == 0)
    local shown = math.min(CONDITION_ROWS, #conditions - conditionOffset)
    panel.addButton:ClearAllPoints()
    panel.addButton:SetPoint("TOPLEFT", panel.conditionList, "TOPLEFT", 4, -math.max(shown, 1) * CONDITION_HEIGHT - 4)
end

refresh = function()
    if not panel then return end
    addon.Widgets.HideMenu()
    refreshHeader()
    refreshRules()
    refreshConditions()
    addon.Main.Refresh()
end
Editor.Refresh = refresh

------------------------------------------------------------------ profile menu

local function report(ok, problem) if not ok then addon.Print(problem or "that did not work") end end

-- Builds a template from the character's spellbook into a new profile and names the spells it could not place.
---@param entry table Templates.LIST entry
---@param text string profile name
local function newFromTemplate(entry, text)
    local Api = addon.Api
    local known = addon.Templates.Resolver(Api.SpellbookSpells(), Api.SpellName, Api.IsSpellKnown)
    local template, missing = entry.build(known)
    local ok, problem = addon.Store.CreateProfileFrom(text, template)
    if ok then
        addon.Store.SetActive(addon.Store.CleanName(text)); selected = 1
        local names = {}
        for _, spellId in ipairs(missing) do names[#names + 1] = Api.SpellName(spellId) or tostring(spellId) end
        addon.Print(("template %s: %d rules%s"):format(entry.name, #template.rules,
            #names > 0 and ("; not in your spellbook: " .. table.concat(names, ", ")) or ""))
    end
    report(ok, problem); refresh()
end

local function profileMenu(owner)
    local entries = {}
    local active = addon.Store.Active()
    for _, name in ipairs(addon.Store.ProfileNames()) do
        entries[#entries + 1] = { text = (name == active and "> " or "   ") .. name,
            func = function() addon.Store.SetActive(name); selected = 1; refresh() end }
    end
    entries[#entries + 1] = { text = "New empty profile...", func = function()
        addon.Widgets.Prompt("Name of the new profile", "", function(text)
            local ok, problem = addon.Store.CreateProfile(text)
            if ok then addon.Store.SetActive(addon.Store.CleanName(text)); selected = 1 end
            report(ok, problem); refresh()
        end)
    end }
    for _, entry in ipairs(addon.Templates.LIST) do
        entries[#entries + 1] = { text = "New from template: " .. entry.name .. "...", func = function()
            addon.Widgets.Prompt("Name of the new profile", entry.name, function(text)
                newFromTemplate(entry, text)
            end)
        end }
    end
    entries[#entries + 1] = { text = "Copy \"" .. active .. "\"...", func = function()
        addon.Widgets.Prompt("Name of the copy", active .. " copy", function(text)
            local ok, problem = addon.Store.CreateProfile(text, active)
            if ok then addon.Store.SetActive(addon.Store.CleanName(text)) end
            report(ok, problem); refresh()
        end)
    end }
    entries[#entries + 1] = { text = "Rename \"" .. active .. "\"...", func = function()
        addon.Widgets.Prompt("New name for \"" .. active .. "\"", active, function(text)
            report(addon.Store.RenameProfile(active, text)); refresh()
        end)
    end }
    entries[#entries + 1] = { text = "Delete \"" .. active .. "\"...", func = function()
        addon.Widgets.Menu(owner, {
            { text = "Yes, delete \"" .. active .. "\" and its rules", func = function()
                addon.Store.DeleteProfile(active); selected = 1; refresh()
            end },
            { text = "Cancel" },
        })
    end }
    addon.Widgets.Menu(owner, entries)
end

------------------------------------------------------------------ rule list

local function addRule(spellId)
    if not spellId then return end
    selected = addon.Store.AddRule(profile(), spellId)
    ruleOffset = math.max(0, selected - RULE_ROWS)
    conditionOffset = 0
    refresh()
end

local function addRuleFromCursor() addRule(takeCursorSpell()) end

local function ruleTooltip(line)
    local rule = profile().rules[line.index]
    local latest = addon.Main.Latest()
    if not rule then return end
    GameTooltip:SetOwner(line, "ANCHOR_RIGHT")
    GameTooltip:SetText(("Priority %d: %s"):format(line.index, spellName(rule.spell)))
    local result = latest and latest.evaluation.results[line.index]
    if result then
        GameTooltip:AddLine("Right now: " .. paint(result.state, result.state:upper()), 1, 1, 1)
        for _, check in ipairs(result.checks) do
            local state = check.enabled and addon.Widgets.StateOf(check.value) or "off"
            GameTooltip:AddLine(paint(state, "  " .. check.label .. ": " .. check.detail) .. paint(check.source, " [" .. check.source .. "]"))
        end
    end
    GameTooltip:AddLine("Click to edit its conditions.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function createRuleLine(parent, row)
    local W = addon.Widgets
    local line = CreateFrame("Button", nil, parent)
    line:SetSize(LEFT_WIDTH - 8, RULE_HEIGHT)
    line:SetPoint("TOPLEFT", 0, -(row - 1) * RULE_HEIGHT)
    line:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    line.selected = line:CreateTexture(nil, "BACKGROUND")
    line.selected:SetAllPoints()
    line.selected:SetColorTexture(0.2, 0.5, 1, 0.25)
    line.dot = W.Dot(line, 8)
    line.dot:SetPoint("LEFT", 4, 0)
    line.check = W.Check(line, function(checked)
        local rule = profile().rules[line.index]
        if rule then rule.enabled = checked; refresh() end
    end)
    line.check:SetPoint("LEFT", 14, 0)
    line.priority = line:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    line.priority:SetPoint("LEFT", 36, 0)
    line.priority:SetWidth(16)
    line.priority:SetJustifyH("RIGHT")
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(20, 20)
    line.icon:SetPoint("LEFT", 56, 0)
    line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.text:SetPoint("LEFT", 80, 0)
    line.text:SetWidth(122)
    line.text:SetJustifyH("LEFT")
    line.text:SetWordWrap(false)
    line.tag = line:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    line.tag:SetPoint("LEFT", 204, 0)
    line.tag:SetWidth(44)
    line.tag:SetJustifyH("LEFT")
    line.remove = W.Button(line, "x", 24, 20, function()
        addon.Store.RemoveRule(profile(), line.index)
        if selected > line.index then selected = selected - 1 end
        refresh()
    end)
    line.remove:SetPoint("RIGHT", -2, 0)
    line.down = W.Button(line, "v", 24, 20, function()
        local index = addon.Store.MoveRule(profile(), line.index, 1)
        if selected == line.index then selected = index end
        refresh()
    end)
    line.down:SetPoint("RIGHT", line.remove, "LEFT", -2, 0)
    line.up = W.Button(line, "^", 24, 20, function()
        local index = addon.Store.MoveRule(profile(), line.index, -1)
        if selected == line.index then selected = index end
        refresh()
    end)
    line.up:SetPoint("RIGHT", line.down, "LEFT", -2, 0)
    line:SetScript("OnClick", function()
        if addon.Api.CursorSpell() then addRuleFromCursor(); return end
        selected = line.index; conditionOffset = 0; refresh()
    end)
    line:SetScript("OnReceiveDrag", addRuleFromCursor)
    line:SetScript("OnEnter", ruleTooltip)
    line:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return line
end

------------------------------------------------------------------ condition rows

local function conditionOf(line)
    local rule = selectedRule()
    return rule and rule.conditions and rule.conditions[line.index], rule
end

local function pickSpellFor(line)
    local condition = conditionOf(line)
    if not condition then return end
    addon.Picker.Open("Choose the spell or effect to check", function(spellId)
        condition.spell = spellId
        refresh()
    end)
end

local function spellMenu(button, line)
    local condition, rule = conditionOf(line)
    if not condition then return end
    local entries = { { text = "This rule's spell (" .. spellName(rule.spell) .. ")",
        func = function() condition.spell = nil; refresh() end } }
    local seen = { [rule.spell] = true }
    for _, other in ipairs(profile().rules) do
        if not seen[other.spell] then
            seen[other.spell] = true
            entries[#entries + 1] = { text = spellName(other.spell), func = function() condition.spell = other.spell; refresh() end }
        end
    end
    entries[#entries + 1] = { text = "Search all spells and effects...", func = function() pickSpellFor(line) end }
    entries[#entries + 1] = { text = "or drop a spell from the spellbook here", disabled = true }
    addon.Widgets.Menu(button, entries)
end

local function slotMenu(button, line)
    local condition = conditionOf(line)
    if not condition then return end
    local entries = {}
    for slot, label in ipairs(SLOT_LABELS) do
        entries[#entries + 1] = { text = label, func = function() condition.slot = slot; refresh() end }
    end
    addon.Widgets.Menu(button, entries)
end

local function dispelMenu(button, line)
    local condition = conditionOf(line)
    if not condition then return end
    local entries = {}
    for _, dispel in ipairs(addon.Store.DISPEL_TYPES) do
        entries[#entries + 1] = { text = dispel, func = function() condition.dispel = dispel; refresh() end }
    end
    addon.Widgets.Menu(button, entries)
end

local function kindEntries(choose)
    local entries = {}
    for _, kind in ipairs(addon.Store.KINDS) do
        entries[#entries + 1] = { text = KIND_LABELS[kind] or kind, func = function() choose(kind) end }
    end
    return entries
end

local function dropOnTarget(line)
    local condition = conditionOf(line)
    if not condition or not SPELL_KINDS[condition.kind] then return false end
    local spellId = takeCursorSpell()
    if not spellId then return false end
    condition.spell = spellId
    refresh()
    return true
end

local function saveSeconds(line)
    local condition = conditionOf(line)
    if not condition then return end
    local value = tonumber(line.seconds:GetText())
    condition.seconds = (value and value >= 0) and value or 0
    line.seconds:SetText(tostring(condition.seconds))
    refresh()
end

local function saveTrust(line)
    local condition = conditionOf(line)
    if not condition then return end
    local value = tonumber(line.trust:GetText())
    condition.combatTrust = (value and value > 0) and value or nil
    line.trust:SetText(tostring(condition.combatTrust or 0))
    refresh()
end

local function label(parent, text, template)
    local fontString = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    fontString:SetText(text)
    return fontString
end

local function createConditionLine(parent, row)
    local W = addon.Widgets
    local line = CreateFrame("Frame", nil, parent)
    line:SetSize(RIGHT_WIDTH, CONDITION_HEIGHT)
    line:SetPoint("TOPLEFT", 0, -(row - 1) * CONDITION_HEIGHT)
    local background = line:CreateTexture(nil, "BACKGROUND")
    background:SetPoint("TOPLEFT", 0, -1)
    background:SetPoint("BOTTOMRIGHT", 0, 3)
    background:SetColorTexture(1, 1, 1, row % 2 == 0 and 0.03 or 0.06)
    line.dot = W.Dot(line, 8)
    line.dot:SetPoint("TOPLEFT", 4, -9)
    line.number = label(line, "", "GameFontNormalSmall")
    line.number:SetPoint("TOPLEFT", 14, -7)
    line.check = W.Check(line, function(checked)
        local condition = conditionOf(line)
        if condition then condition.enabled = checked; refresh() end
    end)
    line.check:SetPoint("TOPLEFT", 28, -2)
    tooltip(line.check, "On / off", "Switch this condition off to ignore it without deleting it.")
    line.negate = W.Button(line, "", 62, 22, function()
        local condition = conditionOf(line)
        if condition then condition.negate = not condition.negate; refresh() end
    end)
    line.negate:SetPoint("TOPLEFT", 52, -2)
    tooltip(line.negate, "when / unless", "\"when\": the condition must be true. \"unless\": it must be false (for example "
        .. "\"unless my buff is up\" means the buff is missing). Click to switch.")
    line.kind = W.Button(line, "", 120, 22, function(self)
        local condition = conditionOf(line)
        if not condition then return end
        addon.Widgets.Menu(self, kindEntries(function(kind) addon.Store.SetConditionKind(condition, kind); refresh() end))
    end)
    line.kind:SetPoint("LEFT", line.negate, "RIGHT", 4, 0)
    tooltip(line.kind, "What to check", function()
        local condition = conditionOf(line)
        return condition and KIND_HELP[condition.kind] or ""
    end)
    line.target = W.Button(line, "", 132, 22, function(self)
        local condition = conditionOf(line)
        if not condition then return end
        if condition.kind == "totem" then slotMenu(self, line)
        elseif DISPEL_KINDS[condition.kind] then dispelMenu(self, line)
        elseif not dropOnTarget(line) then spellMenu(self, line) end
    end)
    line.target:SetPoint("LEFT", line.kind, "RIGHT", 4, 0)
    line.target:SetScript("OnReceiveDrag", function() dropOnTarget(line) end)
    tooltip(line.target, "Which spell or totem", "Click to choose, or drop a spell from the spellbook on it.")
    line.atLeast = label(line, ">=")
    line.atLeast:SetPoint("LEFT", line.target, "RIGHT", 6, 0)
    line.seconds = CreateFrame("EditBox", nil, line, "InputBoxTemplate")
    line.seconds:SetSize(32, 20)
    line.seconds:SetAutoFocus(false)
    line.seconds:SetMaxLetters(5)
    line.seconds:SetPoint("LEFT", line.atLeast, "RIGHT", 8, 0)
    line.seconds:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    line.seconds:SetScript("OnEditFocusLost", function() saveSeconds(line) end)
    line.seconds:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    tooltip(line.seconds, "Seconds left", "0: it only has to be there. More: it must have at least this much time left.")
    line.unit = label(line, "s")
    line.unit:SetPoint("LEFT", line.seconds, "RIGHT", 2, 0)
    line.remove = W.Button(line, "x", 24, 20, function()
        local rule = selectedRule()
        if rule then addon.Store.RemoveCondition(rule, line.index); refresh() end
    end)
    line.remove:SetPoint("TOPRIGHT", -2, -3)
    line.trustUnit = label(line, "s")
    line.trustUnit:SetPoint("TOPRIGHT", -30, -31)
    line.trust = CreateFrame("EditBox", nil, line, "InputBoxTemplate")
    line.trust:SetSize(32, 18)
    line.trust:SetAutoFocus(false)
    line.trust:SetMaxLetters(4)
    line.trust:SetPoint("RIGHT", line.trustUnit, "LEFT", -2, 0)
    line.trust:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    line.trust:SetScript("OnEditFocusLost", function() saveTrust(line) end)
    line.trust:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    line.trustLabel = label(line, "hidden: gone after")
    line.trustLabel:SetPoint("RIGHT", line.trust, "LEFT", -8, 0)
    tooltip(line.trust, "While the client hides it", "In a fight the client hides buffs, so this one is followed from "
        .. "your cast (or the read before the fight). A shield whose charges get used up cannot be seen going: set "
        .. "how many seconds to believe it, then it counts as gone and is recommended again. 0: believe the full duration.")
    line.info = label(line, "")
    line.info:SetPoint("TOPLEFT", 30, -28)
    line.info:SetWidth(RIGHT_WIDTH - 36)
    line.info:SetJustifyH("LEFT")
    line.info:SetWordWrap(false)
    return line
end

------------------------------------------------------------------ panel

local function scrollWith(frame, onScroll)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta) onScroll(delta); refresh() end)
end

local function createHeader()
    local W = addon.Widgets
    panel.profileButton = W.Button(panel, "", 230, 22, function(self) profileMenu(self) end)
    panel.profileButton:SetPoint("TOPLEFT", 12, -32)
    tooltip(panel.profileButton, "Profiles", "Each profile is its own rule list; every character remembers its own. "
        .. "Switch, create, copy, rename or delete here.")
    panel.validationButton = W.Button(panel, "Validation", 92, 22, function() addon.Validation.Toggle() end)
    panel.validationButton:SetPoint("TOPRIGHT", -14, -32)
    tooltip(panel.validationButton, "Validation panel", "Every rule and check live, where each value comes from, "
        .. "the recommendation history and your recorded fights.")
    panel.catalogueButton = W.Button(panel, "Spell catalogue", 116, 22, function() addon.Picker.Open() end)
    panel.catalogueButton:SetPoint("RIGHT", panel.validationButton, "LEFT", -4, 0)
    panel.lockButton = W.Button(panel, "", 106, 22, function()
        addon.Display.SetLocked(not addon.Display.IsLocked()); refresh()
    end)
    panel.lockButton:SetPoint("RIGHT", panel.catalogueButton, "LEFT", -4, 0)
    panel.windowButton = W.Button(panel, "", 106, 22, function()
        addon.Display.SetShown(not addon.Display.IsShown()); refresh()
    end)
    panel.windowButton:SetPoint("RIGHT", panel.lockButton, "LEFT", -4, 0)
    panel.nextButton = W.Button(panel, "", 104, 22, function(self)
        local entries = {}
        for count = 0, addon.Store.MAX_NEXT_COUNT do
            entries[#entries + 1] = { text = (count == addon.Store.NextCount() and "> " or "   ") .. count
                .. (count == 1 and " icon" or " icons") .. " after the big one",
                func = function() addon.Display.SetNextCount(count); refresh() end }
        end
        addon.Widgets.Menu(self, entries)
    end)
    panel.nextButton:SetPoint("LEFT", panel.profileButton, "RIGHT", 8, 0)
    tooltip(panel.nextButton, "Up next", "How many small icons the window shows after the big one (0 to "
        .. addon.Store.MAX_NEXT_COUNT .. "). Icons whose rules share a priority level get one border around them.")
end

local function createRuleList()
    local W = addon.Widgets
    local drop = CreateFrame("Button", nil, panel, "BackdropTemplate")
    drop:SetSize(LEFT_WIDTH - 96, 40)
    drop:SetPoint("TOPLEFT", 12, -62)
    W.Backdrop(drop)
    drop:SetBackdropColor(0.1, 0.25, 0.45, 0.6)
    drop:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    label(drop, "Drop a spell here\nto add a rule"):SetPoint("CENTER")
    drop:SetScript("OnReceiveDrag", addRuleFromCursor)
    drop:SetScript("OnClick", addRuleFromCursor)
    local find = W.Button(panel, "Find...", 80, 40, function()
        addon.Picker.Open("Add a rule for which spell?", addRule)
    end)
    find:SetPoint("LEFT", drop, "RIGHT", 4, 0)
    tooltip(find, "Add a rule from the catalogue", "Search every spell by name or id (scan once per session).")

    local order = label(panel, "Priority: rule 1 first. The first rule that passes is shown big,\nthe next passing ones small beside it (\"=\": same level).")
    order:SetPoint("TOPLEFT", drop, "BOTTOMLEFT", 0, -6)
    order:SetJustifyH("LEFT")
    order:SetTextColor(0.7, 0.7, 0.7)

    local ruleList = CreateFrame("Frame", nil, panel)
    ruleList:SetSize(LEFT_WIDTH - 8, RULE_ROWS * RULE_HEIGHT)
    ruleList:SetPoint("TOPLEFT", drop, "BOTTOMLEFT", 0, -36)
    panel.ruleLines = {}
    for row = 1, RULE_ROWS do panel.ruleLines[row] = createRuleLine(ruleList, row) end
    panel.emptyText = label(ruleList, "No rules yet. To start:\n\n1. Open your spellbook (P).\n2. Drag a spell onto the blue box "
        .. "above.\n3. Click the new rule and add conditions on the right.\n4. Order the rules with ^ and v: top = most important.")
    panel.emptyText:SetPoint("TOPLEFT", 8, -10)
    panel.emptyText:SetJustifyH("LEFT")
    scrollWith(ruleList, function(delta) ruleOffset = ruleOffset - delta end)
end

local function createDetail()
    local W = addon.Widgets
    local detail = CreateFrame("Frame", nil, panel)
    detail:SetPoint("TOPLEFT", LEFT_WIDTH + 24, -62)
    detail:SetPoint("BOTTOMRIGHT", -12, 12)
    panel.detail = detail

    panel.ruleIcon = W.Icon(detail, 36)
    panel.ruleIcon:SetPoint("TOPLEFT")
    local function replaceSpell(spellId)
        local rule = selectedRule()
        if rule and spellId then rule.spell = spellId; refresh() end
    end
    panel.ruleIcon:SetScript("OnReceiveDrag", function() replaceSpell(takeCursorSpell()) end)
    panel.ruleIcon:SetScript("OnClick", function()
        local spellId = takeCursorSpell()
        if spellId then replaceSpell(spellId) else addon.Picker.Open("Replace this rule's spell", replaceSpell) end
    end)
    tooltip(panel.ruleIcon, "This rule's spell", "Drop another spell here, or click to pick one, to replace it.")
    panel.ruleName = detail:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    panel.ruleName:SetPoint("TOPLEFT", panel.ruleIcon, "TOPRIGHT", 8, -1)
    panel.ruleStatus = label(detail, "")
    panel.ruleStatus:SetPoint("TOPLEFT", panel.ruleName, "BOTTOMLEFT", 0, -4)
    panel.ruleStatus:SetWidth(RIGHT_WIDTH - 50)
    panel.ruleStatus:SetJustifyH("LEFT")
    panel.ruleStatus:SetWordWrap(false)

    panel.readyDot = W.Dot(detail, 8)
    panel.readyDot:SetPoint("TOPLEFT", 4, -55)
    panel.readyCheck = W.Check(detail, function(checked)
        local rule = selectedRule()
        if rule then rule.checkReady = checked; refresh() end
    end)
    panel.readyCheck:SetPoint("TOPLEFT", 28, -48)
    panel.readyText = label(detail, "")
    panel.readyText:SetPoint("LEFT", panel.readyCheck, "RIGHT", 2, 0)
    panel.readyNow = label(detail, "")
    panel.readyNow:SetPoint("LEFT", panel.readyText, "RIGHT", 8, 0)

    panel.matchButton = W.Button(detail, "", 250, 22, function()
        local rule = selectedRule()
        if rule then rule.match = rule.match == "any" and "all" or "any"; refresh() end
    end)
    panel.matchButton:SetPoint("TOPLEFT", 0, -78)
    tooltip(panel.matchButton, "All or any", "ALL: every condition must hold. ANY: one is enough (\"this or that\"). "
        .. "The spell's own cooldown check above always applies. Click to switch.")
    panel.matchNow = label(detail, "")
    panel.matchNow:SetPoint("LEFT", panel.matchButton, "RIGHT", 8, 0)
    panel.matchNow:SetWidth(70)
    panel.matchNow:SetJustifyH("LEFT")
    panel.sameCheck = W.Check(detail, function(checked)
        local rule = selectedRule()
        if rule and selected > 1 then rule.samePriority = checked or nil; refresh() end
    end)
    panel.sameCheck:SetPoint("TOPLEFT", 334, -78)
    panel.sameText = label(detail, "Same priority as the rule above")
    panel.sameText:SetPoint("LEFT", panel.sameCheck, "RIGHT", 2, 0)
    tooltip(panel.sameCheck, "Same priority level", "This rule shares the priority number of the rule above. The "
        .. "list order still picks the big icon, but the window draws one border around icons on the same level.")

    local conditionList = CreateFrame("Frame", nil, detail)
    conditionList:SetSize(RIGHT_WIDTH, CONDITION_ROWS * CONDITION_HEIGHT)
    conditionList:SetPoint("TOPLEFT", 0, -106)
    panel.conditionList = conditionList
    panel.conditionLines = {}
    for row = 1, CONDITION_ROWS do panel.conditionLines[row] = createConditionLine(conditionList, row) end
    panel.noConditions = label(conditionList, "No conditions: the spell is shown whenever it is ready.")
    panel.noConditions:SetPoint("TOPLEFT", 4, -6)
    panel.noConditions:SetTextColor(0.7, 0.7, 0.7)
    scrollWith(conditionList, function(delta) conditionOffset = conditionOffset - delta end)

    panel.addButton = W.Button(detail, "Add condition", 120, 22, function(self)
        local rule = selectedRule()
        if not rule then return end
        addon.Widgets.Menu(self, kindEntries(function(kind)
            local index = addon.Store.AddCondition(rule, kind)
            conditionOffset = math.max(0, index - CONDITION_ROWS)
            refresh()
        end))
    end)

    local legend = label(detail, "Dots: " .. paint("pass", "true") .. "  " .. paint("fail", "false") .. "  "
        .. paint("unknown", "hidden or unknown") .. "  " .. paint("off", "off") .. ".   Sources: "
        .. paint("live", "live") .. " read now, " .. paint("timer", "timer") .. " from your cast, "
        .. paint("pre-combat", "pre-combat") .. " last read before combat, " .. paint("hidden", "hidden") .. " not readable.")
    legend:SetPoint("BOTTOMLEFT", 0, 4)
    legend:SetWidth(RIGHT_WIDTH)
    legend:SetJustifyH("LEFT")
end

local function create()
    panel = addon.Widgets.Panel("Editor", WIDTH, HEIGHT, "Rotation Helper Extreme: rules")
    createHeader()
    createRuleList()
    createDetail()
    panel:SetScript("OnShow", refresh)
    panel:SetScript("OnHide", function() addon.Widgets.HideMenu() end)
end

---@return boolean
function Editor.IsShown() return panel ~= nil and panel:IsShown() end

function Editor.Toggle()
    if not panel then create() end
    panel:SetShown(not panel:IsShown())
end

------------------------------------------------------------------ live status

local function checkText(check)
    if not check then return "" end
    local state = check.enabled and addon.Widgets.StateOf(check.value) or "off"
    return paint(state, "now: " .. check.detail) .. paint(check.source, " [" .. check.source .. "]")
end

local function queuePlace(evaluation, index)
    for place, entry in ipairs(evaluation.queue) do
        if entry.index == index then return place end
    end
end

-- Why the rule is in the state it is, in one line.
local function statusLine(result, place, implicit, rule)
    if result.state == "off" then return paint("off", "Switched off.") end
    if place == 1 then return paint("pass", "Passes: shown now as the spell to press.") end
    if place then return paint("pass", ("Passes: shown as number %d in the queue."):format(place)) end
    if result.state == "pass" then return paint("pass", "Passes, but an earlier rule shows the same spell.") end
    for position, check in ipairs(result.checks) do
        local counts = check.enabled and (rule.match ~= "any" or position <= implicit)
        if counts and check.value ~= true then
            local state = check.value == false and "fail" or "unknown"
            return paint(state, (state == "fail" and "Fails: " or "Unknown: ") .. check.label .. " -> " .. check.detail)
        end
    end
    return paint(result.state, result.state == "fail" and "Fails: none of the conditions holds." or "Unknown: a value is hidden.")
end

-- Colors the dots and fills the live values from the latest evaluation of the active profile.
---@param evaluation table Rules.Evaluate result
---@param facts table
function Editor.UpdateStatus(evaluation, facts)
    if not Editor.IsShown() then return end
    local W = addon.Widgets
    for _, line in ipairs(panel.ruleLines) do
        local result = evaluation.results[line.index]
        local state = result and result.state or "off"
        W.SetDot(line.dot, state)
        local place = queuePlace(evaluation, line.index)
        if place == 1 then line.tag:SetText(paint("pass", "NOW"))
        elseif place then line.tag:SetText(paint("pass", "next " .. place))
        else line.tag:SetText(paint(state, state == "unknown" and "?" or state)) end
    end
    local rule = selectedRule()
    local result = rule and evaluation.results[selected]
    if not result then return end
    local implicit = rule.checkReady ~= false and 2 or 0
    panel.ruleStatus:SetText(statusLine(result, queuePlace(evaluation, selected), implicit, rule))
    if implicit > 0 then
        local ready, usable = result.checks[1], result.checks[2]
        local failing = (ready.value ~= true) and ready or usable
        W.SetDot(panel.readyDot, (ready.value == false or usable.value == false) and "fail"
            or ((ready.value == nil or usable.value == nil) and "unknown" or "pass"))
        panel.readyNow:SetText(checkText(failing))
    else
        W.SetDot(panel.readyDot, "off")
        panel.readyNow:SetText("")
    end
    if rule.match == "any" then
        local holding = 0
        for position = implicit + 1, #result.checks do
            if result.checks[position].enabled and result.checks[position].value == true then holding = holding + 1 end
        end
        panel.matchNow:SetText(paint(holding > 0 and "pass" or "fail", ("now %d holding"):format(holding)))
    else
        panel.matchNow:SetText("")
    end
    for _, line in ipairs(panel.conditionLines) do
        local check = result.checks[implicit + line.index]
        W.SetDot(line.dot, check and (check.enabled and W.StateOf(check.value) or "off") or "off")
        if line:IsShown() and line.sentence then
            line.info:SetText(line.sentence .. "    " .. checkText(check))
        end
    end
end
