local addonName, addon = ...

-- AZEcaught options: the rope icon on nameplates can be turned off, moved and resized. The page is
-- registered in the game's options (Options > AddOns > <title> AZEcaught); /gg caught icon does the same from chat.
-- Settings live in db.ui.caught.icon, shared by the account's characters (AzeCaught.IconSettings, clamped); every change is journaled and applied at once.
---@class AzeCaughtOptionsModule
local Options = {}
addon.AzeCaughtOptions = Options

local AzeCaught = addon.AzeCaught
local Text, Format = addon.Text, addon.Locale.Format

local STEP = { x = 2, y = 2, size = 2 }
local widgets = {}
Options.widgets = widgets

local function apply()
    addon.Catcher.RefreshIcons()
    Options.Refresh()
end

-- toggles or steps one setting (the page's buttons; /gg caught icon sets values directly in Options.Command)
---@param key "shown"|"atTarget"|"x"|"y"|"size"
---@param direction? integer -1 or 1 (numbers)
function Options.Change(key, direction)
    local settings = AzeCaught.IconSettings()
    if key == "shown" or key == "atTarget" then AzeCaught.SetIconSetting(key, not settings[key])
    else AzeCaught.SetIconSetting(key, settings[key] + (direction or 1) * STEP[key]) end
    apply()
end

function Options.Reset()
    AzeCaught.ResetIconSettings()
    apply()
end

function Options.Refresh()
    if not widgets.frame or not addon.db then return end
    local settings = AzeCaught.IconSettings()
    widgets.shownButton:SetLabel(settings.shown and Text["Rope icon: on"] or Text["Rope icon: off"])
    widgets.atTargetButton:SetLabel(settings.atTarget and Text["At the target frame: on"] or Text["At the target frame: off"])
    widgets.values.x:SetText(tostring(settings.x))
    widgets.values.y:SetText(tostring(settings.y))
    widgets.values.size:SetText(tostring(settings.size))
    widgets.preview:SetSize(settings.size, settings.size)
    widgets.preview:SetAlpha(settings.shown and 1 or 0.3)
    Options.RefreshPetView()
    Options.RefreshChallenges()
    Options.RefreshDuels()
end

---@param parent table
---@param y number
---@param key "x"|"y"|"size"
---@param label string
local function stepper(parent, y, key, label)
    local Widgets = addon.UI.Widgets
    local caption = Widgets.CreateFontString(parent, "GameFontHighlight", "LEFT")
    caption:SetPoint("TOPLEFT", 20, y); caption:SetWidth(200); caption:SetText(label)
    local minus = Widgets.CreateButton(parent, "-", 26, 22, function() Options.Change(key, -1) end)
    minus:SetPoint("TOPLEFT", 230, y + 3)
    local value = Widgets.CreateFontString(parent, "GameFontHighlight", "CENTER")
    value:SetPoint("LEFT", minus, "RIGHT", 4, 0); value:SetWidth(44)
    local plus = Widgets.CreateButton(parent, "+", 26, 22, function() Options.Change(key, 1) end)
    plus:SetPoint("LEFT", value, "RIGHT", 4, 0)
    widgets.values[key] = value
end

------------------------------------------------------------------ the minimal pet view

---@param percent number
---@return string
local function percentText(percent) return ("%d%%"):format(math.floor(percent + 0.5)) end

-- A slider from `minimum` to `maximum` percent (OptionsSliderTemplate; clients without it get - and + buttons).
---@param parent table
---@param y number
---@param key "opacity"|"scale"
---@param label string
---@param minimum integer
---@param maximum integer
---@param step integer
local function percentSlider(parent, y, key, label, minimum, maximum, step)
    local Widgets = addon.UI.Widgets
    local caption = Widgets.CreateFontString(parent, "GameFontHighlight", "LEFT")
    caption:SetPoint("TOPLEFT", 20, y); caption:SetWidth(200); caption:SetText(label)
    local value = Widgets.CreateFontString(parent, "GameFontHighlight", "LEFT")
    value:SetPoint("TOPLEFT", 420, y); value:SetWidth(60)
    widgets.petValues[key] = value
    local function set(percent)
        percent = math.max(minimum, math.min(maximum, math.floor(percent / step + 0.5) * step))
        addon.PetView.Set(key, percent / 100)
        Options.Refresh()
    end
    local ok, slider = pcall(CreateFrame, "Slider", nil, parent, "OptionsSliderTemplate")
    if ok and slider then
        slider:SetPoint("TOPLEFT", 230, y + 2); slider:SetWidth(170)
        slider:SetMinMaxValues(minimum, maximum)
        slider:SetValueStep(step)
        if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
        for _, part in ipairs({ "Low", "High", "Text" }) do
            local region = slider[part]
            if type(region) == "table" and type(region.SetText) == "function" then region:SetText("") end
        end
        slider:SetScript("OnValueChanged", function(self, newValue, byUser)
            if widgets.refreshing then return end
            if byUser == false then return end
            set(newValue)
        end)
        widgets.petSliders[key] = slider
        return
    end
    local minus = Widgets.CreateButton(parent, "-", 26, 22, function()
        set(addon.PetView.Settings()[key] * 100 - step)
    end)
    minus:SetPoint("TOPLEFT", 230, y + 3)
    local plus = Widgets.CreateButton(parent, "+", 26, 22, function()
        set(addon.PetView.Settings()[key] * 100 + step)
    end)
    plus:SetPoint("TOPLEFT", 262, y + 3)
end

Options.LAYOUT_ICONS = { carousel = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", circles = "Interface\\Icons\\Ability_Hunter_BeastCall" }

-- Sets the minimal view's layout for several active companions ("carousel" or "circles").
---@param layout "carousel"|"circles"
function Options.SetLayout(layout)
    addon.PetView.Set("layout", layout)
    Options.Refresh()
end

-- The pet view section: start mode, opacity, size, lock, hide in combat, always open, layout (db.ui.petView through
-- PetView.Set).
---@param frame table
---@param y number
function Options.BuildPetView(frame, y)
    local Widgets = addon.UI.Widgets
    widgets.petValues, widgets.petSliders = {}, {}
    local title = Widgets.CreateFontString(frame, "GameFontNormalLarge", "LEFT")
    title:SetPoint("TOPLEFT", 16, y); title:SetText(Text["Minimal view"])
    local note = Widgets.CreateFontString(frame, "GameFontHighlightSmall", "LEFT")
    note:SetPoint("TOPLEFT", 16, y - 22); note:SetWidth(560); note:SetHeight(28)
    note:SetText(Text["Only your companion: round care buttons fill with each need. The icon in the top-left corner switches to the full window and back."])
    widgets.startButton = Widgets.CreateButton(frame, "", 240, 24, function()
        addon.PetView.Set("startMode", addon.PetView.Settings().startMode == "minimal" and "full" or "minimal")
        Options.Refresh()
    end)
    widgets.startButton:SetPoint("TOPLEFT", 20, y - 52)
    -- several active companions: one circle with previous / next, or one circle each (icons, the name in the tooltip)
    local layoutCaption = Widgets.CreateFontString(frame, "GameFontHighlightSmall", "LEFT")
    layoutCaption:SetPoint("TOPLEFT", 280, y - 57); layoutCaption:SetWidth(130); layoutCaption:SetText(Text["Several companions"])
    widgets.layoutButtons = {}
    for index, layout in ipairs(addon.Model.PET_VIEW_LAYOUTS) do
        local button = CreateFrame("Button", nil, frame)
        button:SetSize(24, 24); button:SetPoint("TOPLEFT", 414 + (index - 1) * 30, y - 52)
        button.border = button:CreateTexture(nil, "BACKGROUND"); button.border:SetPoint("TOPLEFT", -2, 2); button.border:SetPoint("BOTTOMRIGHT", 2, -2)
        button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetAllPoints()
        addon.UIHelpers.SetTextureOr(button.icon, Options.LAYOUT_ICONS[layout], { 1, 0.82, 0.2 })
        local highlight = button:CreateTexture(nil, "HIGHLIGHT"); highlight:SetAllPoints(); highlight:SetColorTexture(1, 1, 1, 0.2)
        button:SetScript("OnClick", function() Options.SetLayout(layout) end)
        button:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(layout == "carousel" and Text["One circle, previous / next"] or Text["One circle each"])
            GameTooltip:AddLine(layout == "carousel" and Text["The minimal view shows one active companion; the arrows in its bottom corners switch to the others."]
                or Text["Every active companion gets its own circle; drag each one where you like it."], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        widgets.layoutButtons[layout] = button
    end
    percentSlider(frame, y - 92, "opacity", Text["Opacity"], 20, 100, 5)
    percentSlider(frame, y - 126, "scale", Text["Size"], 50, 200, 10)
    widgets.lockButton = Widgets.CreateButton(frame, "", 200, 24, function()
        addon.PetView.Set("locked", not addon.PetView.Settings().locked)
        Options.Refresh()
    end)
    widgets.lockButton:SetPoint("TOPLEFT", 20, y - 160)
    widgets.combatButton = Widgets.CreateButton(frame, "", 200, 24, function()
        addon.PetView.Set("hideInCombat", not addon.PetView.Settings().hideInCombat)
        Options.Refresh()
    end)
    widgets.combatButton:SetPoint("TOPLEFT", 230, y - 160)
    widgets.neverCloseButton = Widgets.CreateButton(frame, "", 150, 24, function()
        addon.PetView.Set("neverClose", not addon.PetView.Settings().neverClose)
        Options.Refresh()
    end)
    widgets.neverCloseButton:SetPoint("TOPLEFT", 440, y - 160)
    widgets.neverCloseButton:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Text["On: the minimal view stays on screen. Escape, the map, the game menu and death never close it, and closing the full window brings it back."], 1, 1, 1, 1, true)
        GameTooltip:AddLine(Text["Only /gg, the minimap button and the switch to the full window hide it."], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    widgets.neverCloseButton:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    local show = Widgets.CreateButton(frame, Text["Show minimal view"], 200, 24, function() addon.UI.SetMode("minimal") end)
    show:SetPoint("TOPLEFT", 20, y - 192)
    local tour = Widgets.CreateButton(frame, Text["Show the tour"], 160, 24, function() addon.TourArrow.Start() end)
    tour:SetPoint("TOPLEFT", 230, y - 192)
end

-- Turns one challenge announcement on or off (db.ui.challenges through Challenges.Settings).
---@param key "chat"|"banner"|"sound"
function Options.ToggleChallenge(key)
    local settings = addon.Challenges.Settings()
    settings[key] = not settings[key]
    Options.RefreshChallenges()
end

-- The challenge section: my guild chat line, the banner and its sound, each on or off.
---@param frame table
---@param y number
function Options.BuildChallenges(frame, y)
    local Widgets = addon.UI.Widgets
    local title = Widgets.CreateFontString(frame, "GameFontNormalLarge", "LEFT")
    title:SetPoint("TOPLEFT", 16, y); title:SetText(Text["Challenges"])
    widgets.challengeButtons = {}
    for index, key in ipairs({ "chat", "banner", "sound" }) do
        local button = Widgets.CreateButton(frame, "", 180, 24, function() Options.ToggleChallenge(key) end)
        button:SetPoint("TOPLEFT", 20 + (index - 1) * 190, y - 30)
        widgets.challengeButtons[key] = button
    end
end

function Options.RefreshChallenges()
    local buttons = widgets.challengeButtons
    if not buttons then return end
    local settings = addon.Challenges.Settings()
    buttons.chat:SetLabel(settings.chat and Text["Guild chat line: on"] or Text["Guild chat line: off"])
    buttons.banner:SetLabel(settings.banner and Text["Banner: on"] or Text["Banner: off"])
    buttons.sound:SetLabel(settings.sound and Text["Sound: on"] or Text["Sound: off"])
end

-- The section for duels with other guilds: on or off, other players' creature nicknames, and the blocked players, each
-- with an icon that takes the block back.
---@param frame table
---@param y number
function Options.BuildOutsideDuels(frame, y)
    local Widgets, OutsideDuels = addon.UI.Widgets, addon.OutsideDuels
    local title = Widgets.CreateFontString(frame, "GameFontNormalLarge", "LEFT")
    title:SetPoint("TOPLEFT", 16, y); title:SetText(Text["Duels with other guilds"])
    local function hover(button, text)
        button:HookScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(type(text) == "function" and text() or text, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        button:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    widgets.outsideButton = Widgets.CreateButton(frame, "", 200, 24, function()
        addon.OutsideChannel.SetOn(not OutsideDuels.IsOn())
        Options.RefreshDuels()
    end)
    widgets.outsideButton:SetPoint("TOPLEFT", 20, y - 30)
    hover(widgets.outsideButton, function() return addon.OutsideDuelsPrompt.Body() end)   -- that file loads after this one
    widgets.nicknamesButton = Widgets.CreateButton(frame, "", 200, 24, function()
        OutsideDuels.SetShowsNicknames(not OutsideDuels.ShowsNicknames())
        Options.RefreshDuels()
    end)
    widgets.nicknamesButton:SetPoint("TOPLEFT", 230, y - 30)
    hover(widgets.nicknamesButton, Text["Players can name their creatures as they like. Off: you see the creature's own name instead, in your guild too."])
    widgets.blockedTitle = Widgets.CreateFontString(frame, "GameFontHighlight", "LEFT")
    widgets.blockedTitle:SetPoint("TOPLEFT", 20, y - 66); widgets.blockedTitle:SetWidth(410)
    widgets.blockedList = Widgets.CreateScrollList(frame, 410, Widgets.ROW_HEIGHT * Options.BLOCKED_ROWS, function(list)
        local row = CreateFrame("Frame", nil, list)
        row.unblock = Widgets.CreateIconButton(row, "decline", 16, Text["Unblock"], function()
            if not row.entry then return end
            OutsideDuels.Unblock(row.entry)
            Options.RefreshDuels()
        end)
        row.unblock:SetPoint("RIGHT", -4, 0)
        row.name = Widgets.CreateFontString(row, "GameFontHighlightSmall", "LEFT")
        row.name:SetPoint("LEFT", 4, 0); row.name:SetWidth(360)
        return row
    end, function(row, name)
        row.entry = name
        row.name:SetText(addon.Utility.Escape(name))
    end)
    widgets.blockedList:SetPoint("TOPLEFT", 20, y - 84)
end

-- The companion duel section: whether guild members' duel invites reach me (off: they are declined, no prompt), and
-- whether combat pauses or ends the duels I start.
---@param frame table
---@param y number
function Options.BuildDuels(frame, y)
    local Widgets = addon.UI.Widgets
    local title = Widgets.CreateFontString(frame, "GameFontNormalLarge", "LEFT")
    title:SetPoint("TOPLEFT", 16, y); title:SetText(Text["Companion duels"])
    widgets.duelAllowButton = Widgets.CreateButton(frame, "", 200, 24, function() Options.ToggleDuelInvites() end)
    widgets.duelAllowButton:SetPoint("TOPLEFT", 20, y - 30)
    -- the battle view's particles (reduced: poses, numbers and icons only), this client only
    widgets.duelEffectsButton = Widgets.CreateButton(frame, "", 200, 24, function() Options.ToggleDuelEffects() end)
    widgets.duelEffectsButton:SetPoint("TOPLEFT", 230, y - 30)
    -- whether this client answers the maintainer's ask for creature knowledge (the next creature library)
    widgets.creatureShareButton = Widgets.CreateButton(frame, "", 200, 24, function()
        addon.CreatureShare.ToggleShare()
        Options.RefreshDuels()
    end)
    widgets.creatureShareButton:SetPoint("TOPLEFT", 20, y - 60)
    -- the crossed-swords icon at a targeted NPC, like the rope icon (/gg caught duelicon on|off does the same)
    widgets.npcIconButton = Widgets.CreateButton(frame, "", 200, 24, function() Options.SetNpcDuelIcon() end)
    widgets.npcIconButton:SetPoint("TOPLEFT", 230, y - 60)
    widgets.npcIconButton:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Text["The duel icon appears next to an NPC you target and cannot attack. Click it for a companion duel."], 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    widgets.npcIconButton:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    widgets.creatureShareButton:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Text["When the addon's maintainer asks, send the creatures you have met (npc, level, look, type, name) for the next creature library. Nothing else is sent."], 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    widgets.creatureShareButton:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    -- what combat does to the duels I start: pause them until both players are out of it, or end them
    widgets.duelCombatButton = Widgets.CreateButton(frame, "", 200, 24, function() Options.ToggleDuelCombat() end)
    widgets.duelCombatButton:SetPoint("TOPLEFT", 20, y - 90)
    widgets.duelCombatButton:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Text["Pause: while a player fights, the duel waits and goes on when both are out of combat. After 5 minutes paused it ends without a winner."], 1, 1, 1, 1, true)
        GameTooltip:AddLine(Text["Your invite carries your choice, so both players follow it. Against NPCs your choice counts."], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    widgets.duelCombatButton:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

function Options.ToggleDuelCombat()
    local settings = addon.Duels.Settings()
    settings.combat = settings.combat == "end" and "pause" or "end"
    AzeCaught.Journal("INFORMATION", "options.duels", "combat now " .. (settings.combat == "end" and "ends" or "pauses") .. " my duels")
    Options.RefreshDuels()
end

function Options.ToggleDuelEffects()
    local settings = AzeCaught.Settings()
    settings.duelEffects = settings.duelEffects ~= "reduced" and "reduced" or nil
    AzeCaught.Journal("INFORMATION", "options.duels", "battle effects were set to " .. (settings.duelEffects or "full"))
    Options.RefreshDuels()
end

-- Turns the NPC duel icon on or off (`shown` nil: toggles) and refreshes the icon at once.
---@param shown? boolean
function Options.SetNpcDuelIcon(shown)
    local settings = addon.Duels.Settings()
    if shown == nil then shown = not settings.npcIcon end
    settings.npcIcon = shown and true or false
    AzeCaught.Journal("INFORMATION", "options.duels", "the NPC duel icon was turned " .. (settings.npcIcon and "on" or "off"))
    addon.DuelInvite.Refresh()
    Options.RefreshDuels()
end

function Options.ToggleDuelInvites()
    local settings = addon.Duels.Settings()
    settings.allow = not settings.allow
    addon.OutsideChannel.OnInvitesAllowed(settings.allow)
    AzeCaught.Journal("INFORMATION", "options.duels", "duel invites were turned " .. (settings.allow and "on" or "off"))
    Options.RefreshDuels()
end

function Options.RefreshDuels()
    if not widgets.duelAllowButton or not addon.db then return end
    if widgets.outsideButton then
        local OutsideDuels = addon.OutsideDuels
        local blocked = OutsideDuels.Blocks()
        widgets.outsideButton:SetLabel(OutsideDuels.IsOn() and Text["Other guilds: on"] or Text["Other guilds: off"])
        widgets.nicknamesButton:SetLabel(OutsideDuels.ShowsNicknames() and Text["Others' nicknames: on"] or Text["Others' nicknames: off"])
        widgets.blockedTitle:SetText(#blocked == 0 and Text["No player is blocked."]
            or Format(Text["Blocked players: {n}"], { n = #blocked }))
        widgets.blockedList:SetShown(#blocked > 0)
        widgets.blockedList:SetData(blocked)
    end
    widgets.duelAllowButton:SetLabel(addon.Duels.Settings().allow and Text["Duel invites: on"] or Text["Duel invites: off"])
    if widgets.duelCombatButton then
        widgets.duelCombatButton:SetLabel(addon.Duels.Settings().combat == "end" and Text["In combat: end duel"]
            or Text["In combat: pause duel"])
    end
    if widgets.npcIconButton then
        widgets.npcIconButton:SetLabel(addon.Duels.Settings().npcIcon and Text["NPC duel icon: on"] or Text["NPC duel icon: off"])
    end
    if widgets.creatureShareButton then
        widgets.creatureShareButton:SetLabel(addon.CreatureShare.Settings().share and Text["Share creature knowledge: on"]
            or Text["Share creature knowledge: off"])
    end
    if widgets.duelEffectsButton then
        widgets.duelEffectsButton:SetLabel(AzeCaught.Settings().duelEffects == "reduced" and Text["Battle effects: reduced"]
            or Text["Battle effects: full"])
    end
end

-- Labels and slider positions of the pet view section.
function Options.RefreshPetView()
    if not (widgets.startButton and widgets.lockButton and widgets.combatButton) then return end
    local settings = addon.PetView.Settings()
    widgets.startButton:SetLabel(settings.startMode == "minimal" and Text["Opens with: minimal view"] or Text["Opens with: full view"])
    widgets.lockButton:SetLabel(settings.locked and Text["Position: locked"] or Text["Position: movable"])
    widgets.combatButton:SetLabel(settings.hideInCombat and Text["In combat: hidden"] or Text["In combat: shown"])
    if widgets.neverCloseButton then
        widgets.neverCloseButton:SetLabel(settings.neverClose and Text["Always open: on"] or Text["Always open: off"])
    end
    for layout, button in pairs(widgets.layoutButtons or {}) do
        local chosen = settings.layout == layout
        button.border:SetColorTexture(chosen and 1 or 0, chosen and 0.82 or 0, chosen and 0.2 or 0, chosen and 1 or 0.8)
        pcall(button.icon.SetDesaturated, button.icon, not chosen)
        button.icon:SetAlpha(chosen and 1 or 0.55)
    end
    widgets.refreshing = true
    for key, value in pairs(widgets.petValues) do
        local percent = settings[key] * 100
        value:SetText(percentText(percent))
        local slider = widgets.petSliders[key]
        if slider then slider:SetValue(percent) end
    end
    widgets.refreshing = false
end

-- The rope icon section: on/off, at the target frame, position, size, reset and a preview.
---@param frame table
---@param y number
function Options.BuildIcon(frame, y)
    local Widgets = addon.UI.Widgets
    local title = Widgets.CreateFontString(frame, "GameFontNormalLarge", "LEFT")
    title:SetPoint("TOPLEFT", 16, y); title:SetText(widgets.frame.name)
    local note = Widgets.CreateFontString(frame, "GameFontHighlightSmall", "LEFT")
    note:SetPoint("TOPLEFT", 16, y - 24); note:SetWidth(560); note:SetHeight(28)
    note:SetText(Text["The rope icon appears above a weak enemy's nameplate. The key binding and /gg catch work even when it is off."])
    widgets.shownButton = Widgets.CreateButton(frame, "", 200, 24, function() Options.Change("shown") end)
    widgets.shownButton:SetPoint("TOPLEFT", 20, y - 56)
    -- less immersive, easier: the icons sit next to the target frame (current target only) instead of on nameplates
    widgets.atTargetButton = Widgets.CreateButton(frame, "", 200, 24, function() Options.Change("atTarget") end)
    widgets.atTargetButton:SetPoint("TOPLEFT", 230, y - 56)
    widgets.atTargetButton:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Text["At the target frame"])
        GameTooltip:AddLine(Text["The rope icon and the catch items show next to the target frame, for your target only, instead of on the nameplates."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    widgets.atTargetButton:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    stepper(frame, y - 96, "x", Text["Move left / right"])
    stepper(frame, y - 126, "y", Text["Move down / up"])
    stepper(frame, y - 156, "size", Text["Size"])
    local reset = Widgets.CreateButton(frame, Text["Reset"], 120, 22, function() Options.Reset() end)
    reset:SetPoint("TOPLEFT", 20, y - 192)
    -- a preview of the round icon (its size follows the setting, at most the largest icon)
    local preview = frame:CreateTexture(nil, "ARTWORK")
    preview:SetPoint("TOPLEFT", 400, y - 104)
    preview:SetSize(AzeCaught.ICON_LIMITS.size[2], AzeCaught.ICON_LIMITS.size[2])
    addon.UIHelpers.SetTextureOr(preview, addon.Catcher.ROPE_ICON, { 1, 0.82, 0.2 })
    pcall(function()
        local mask = frame:CreateMaskTexture()
        mask:SetTexture(addon.Catcher.CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(preview)
        preview:AddMaskTexture(mask)
    end)
    widgets.preview = preview
end

-- The page's sections from the top: each build gets the page and its top y; height is the room it takes, the gap
-- to the next section included. A new option goes into a section here and the page grows with it.
Options.BLOCKED_ROWS = 5
Options.SECTIONS = {
    { key = "icon", height = 244, build = function(frame, y) Options.BuildIcon(frame, y) end },
    { key = "petView", height = 236, build = function(frame, y) Options.BuildPetView(frame, y) end },
    { key = "challenges", height = 70, build = function(frame, y) Options.BuildChallenges(frame, y) end },
    { key = "duels", height = 130, build = function(frame, y) Options.BuildDuels(frame, y) end },
    { key = "outside", height = 200, build = function(frame, y) Options.BuildOutsideDuels(frame, y) end },
}
Options.TOP = 16
Options.CONTENT_WIDTH = 600
Options.WHEEL_STEP = 40

-- The top y of every section (key -> negative offset from the page's top) and the page's full height.
---@param sections? table[]
---@return table<string, number> tops, number height
function Options.Layout(sections)
    local tops, y = {}, -Options.TOP
    for _, section in ipairs(sections or Options.SECTIONS) do
        tops[section.key] = y
        y = y - section.height
    end
    return tops, -y
end

-- Where one wheel step takes the page: `delta` 1 is up; never above the top or past the end.
---@param offset number
---@param delta number
---@param contentHeight number
---@param viewHeight number
---@return number
function Options.WheelOffset(offset, delta, contentHeight, viewHeight)
    local maximum = math.max(0, (tonumber(contentHeight) or 0) - (tonumber(viewHeight) or 0))
    return math.max(0, math.min(maximum, (tonumber(offset) or 0) - (tonumber(delta) or 0) * Options.WHEEL_STEP))
end

-- The scroll frame inside the page: the client's scroll frame with its bar, or a plain one (wheel only) where the
-- template is missing. Its child `content` is as wide as the scroll frame and as high as the sections.
---@param frame table
---@return table scroll, table content
local function buildScroll(frame)
    local ok, scroll = pcall(CreateFrame, "ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    local templated = ok and scroll and true or false
    if not templated then scroll = CreateFrame("ScrollFrame", nil, frame) end
    scroll:SetPoint("TOPLEFT", 0, -4)
    -- the template's bar sits right of the scroll frame: room for it inside the page
    scroll:SetPoint("BOTTOMRIGHT", templated and -28 or -4, 4)
    local content = CreateFrame("Frame", nil, scroll)
    local _, height = Options.Layout()
    content:SetSize(Options.CONTENT_WIDTH, height)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    if not templated then
        scroll:SetScript("OnMouseWheel", function(self, delta)
            self:SetVerticalScroll(Options.WheelOffset(self:GetVerticalScroll(), delta, height, self:GetHeight()))
        end)
    end
    scroll:SetScript("OnSizeChanged", function(_, width)
        width = tonumber(width)
        if width and width > 0 then content:SetWidth(math.max(Options.CONTENT_WIDTH, width)) end
    end)
    widgets.scrollTemplated = templated
    return scroll, content
end

function Options.Build()
    if widgets.frame then return widgets.frame end
    local frame = CreateFrame("Frame")
    -- a new frame starts shown: hidden here, so the options window's Show() is a real change and OnShow fills it
    frame:Hide()
    frame.name = addon.TITLE .. " AZEcaught"
    widgets.frame, widgets.values = frame, {}
    local scroll, content = buildScroll(frame)
    widgets.scroll, widgets.content = scroll, content
    local tops = Options.Layout()
    for _, section in ipairs(Options.SECTIONS) do section.build(content, tops[section.key]) end
    -- opening the page starts at the top; while it is open the position stays (the refresh hooks keep it)
    frame:SetScript("OnShow", function()
        scroll:SetVerticalScroll(0)
        Options.Refresh()
    end)
    -- the refresh hooks the options window calls (Settings: OnRefresh, older interface options: refresh)
    frame.OnRefresh = function() Options.Refresh() end
    frame.refresh = frame.OnRefresh
    -- register in the game's options: the Settings API (current clients) or the older interface options
    local registered, problem = pcall(function()
        if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
            local category = Settings.RegisterCanvasLayoutCategory(frame, frame.name)
            Settings.RegisterAddOnCategory(category)
            Options.category = category
            return
        end
        if InterfaceOptions_AddCategory then InterfaceOptions_AddCategory(frame) end
    end)
    AzeCaught.Journal(registered and "DEBUG" or "WARNING", "options", registered and "the options page was registered"
        or "the options page could not be registered", { error = problem and tostring(problem) or nil })
    return frame
end

-- /gg caught icon [on|off|target on|target off|x <n>|y <n>|size <n>|reset]
function Options.Command(arguments)
    local word, number = (arguments or ""):match("^%s*(%S*)%s*(%-?%d*)")
    word = (word or ""):lower()
    local targetSwitch = (arguments or ""):lower():match("^%s*target%s+(%a+)")
    if word == "target" and (targetSwitch == "on" or targetSwitch == "off") then AzeCaught.SetIconSetting("atTarget", targetSwitch == "on")
    elseif word == "on" or word == "off" then AzeCaught.SetIconSetting("shown", word == "on")
    elseif (word == "x" or word == "y" or word == "size") and number ~= "" then AzeCaught.SetIconSetting(word, tonumber(number))
    elseif word == "reset" then AzeCaught.ResetIconSettings() end
    apply()
    local settings = AzeCaught.IconSettings()
    addon.Print(Format(Text["Rope icon: {shown}, x {x}, y {y}, size {size}. Options > AddOns > {title}."], { shown = settings.shown
        and Text["on"] or Text["off"], x = settings.x, y = settings.y, size = settings.size, title = widgets.frame and widgets.frame.name or "" }))
end

addon.Log.Protected("caught.options", "building the AZEcaught options failed", Options.Build)
