local addonName, addon = ...

-- The one-time question whether companion duels with players of other guilds are wanted: a small window some seconds
-- after the login, out of combat and outside dungeons. Closing it any other way than Yes means No; the choice can be
-- changed in the AZEcaught options.
---@class OutsideDuelsPromptModule
local Prompt = {}
addon.OutsideDuelsPrompt = Prompt

local Text = addon.Text

Prompt.WIDTH, Prompt.PADDING, Prompt.ICON_SIZE = 340, 12, 40
Prompt.BUTTON_WIDTH, Prompt.BUTTON_HEIGHT = 120, 24
Prompt.TOP_OFFSET = -200
Prompt.FIRST_LOOK, Prompt.LOOK_EVERY = 20, 15   -- seconds after the login, and between two looks for a quiet moment

local widgets = {}
Prompt.widgets = widgets

-- The window's rectangles for a text of `textHeight` pixels (from its top left, y down).
---@param textHeight number
---@return { width: number, height: number, rects: table[] }
function Prompt.Layout(textHeight)
    local width, padding = Prompt.WIDTH, Prompt.PADDING
    local left = padding + Prompt.ICON_SIZE + 10
    local textBottom = math.max(padding + Prompt.ICON_SIZE, 34 + math.ceil(textHeight))
    local top = textBottom + 12
    local bottom = top + Prompt.BUTTON_HEIGHT
    return { width = width, height = bottom + padding, rects = {
        { name = "icon", layer = "panel", left = padding, right = padding + Prompt.ICON_SIZE, top = padding, bottom = padding + Prompt.ICON_SIZE },
        { name = "title", layer = "panel", left = left, right = width - padding, top = padding, bottom = 28 },
        { name = "text", layer = "panel", left = left, right = width - padding, top = 34, bottom = textBottom },
        { name = "yes", layer = "panel", left = width - padding - 2 * Prompt.BUTTON_WIDTH - 8, right = width - padding - Prompt.BUTTON_WIDTH - 8,
            top = top, bottom = bottom },
        { name = "no", layer = "panel", left = width - padding - Prompt.BUTTON_WIDTH, right = width - padding, top = top, bottom = bottom },
    } }
end

---@return string
function Prompt.Body()
    return Text["Challenge players of other guilds who stand near you, and be challenged by them. Your guild's boards, dailies and weeklies stay in your guild."]
        .. "\n\n" .. Text["To find each other, the addon joins a hidden chat channel. Other players there can see that you play GuildGames."]
end

---@param isWanted boolean
function Prompt.Answer(isWanted)
    if Prompt.isAnswered then return end
    Prompt.isAnswered = true
    addon.OutsideChannel.SetOn(isWanted)
    addon.Log.Information("outside.prompt", "duels with other guilds were answered", { on = isWanted })
    if widgets.frame then widgets.frame:Hide() end
    addon.AzeCaughtOptions.RefreshDuels()
end

local function build()
    if widgets.frame then return widgets.frame end
    local frameName = addon.FRAME_PREFIX .. "OutsideDuelsPrompt"
    local frame = CreateFrame("Frame", frameName, UIParent)
    frame:SetPoint("TOP", UIParent, "TOP", 0, Prompt.TOP_OFFSET)
    frame:SetFrameStrata("DIALOG"); frame:EnableMouse(true); frame:Hide()
    table.insert(UISpecialFrames, frameName)
    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(); background:SetColorTexture(0.05, 0.05, 0.07, 0.95)
    local Widgets = addon.UI.Widgets
    widgets.frame = frame
    widgets.icon = frame:CreateTexture(nil, "ARTWORK")
    addon.UIHelpers.SetTextureOr(widgets.icon, addon.DuelInvite.ICON, addon.DuelInvite.FALLBACK)
    widgets.title = Widgets.CreateFontString(frame, "GameFontNormal", "LEFT")
    widgets.title:SetText(Text["Duels with other guilds?"])
    widgets.text = Widgets.CreateFontString(frame, "GameFontHighlightSmall", "LEFT")
    widgets.text:SetWidth(Prompt.WIDTH - 2 * Prompt.PADDING - Prompt.ICON_SIZE - 10)
    pcall(widgets.text.SetWordWrap, widgets.text, true)
    widgets.text:SetText(Prompt.Body())
    local function answer(isWanted)
        return function() addon.Log.Protected("outside.prompt", "answering failed", Prompt.Answer, isWanted) end
    end
    widgets.yes = Widgets.CreateButton(frame, Text["Yes"], Prompt.BUTTON_WIDTH, Prompt.BUTTON_HEIGHT, answer(true))
    widgets.no = Widgets.CreateButton(frame, Text["No"], Prompt.BUTTON_WIDTH, Prompt.BUTTON_HEIGHT, answer(false))
    -- hiding the whole interface also fires OnHide, but leaves the frame itself shown: that is no answer
    frame:SetScript("OnHide", function(self) if not self:IsShown() then answer(false)() end end)
    return frame
end

function Prompt.Show()
    local frame = build()
    local layout = Prompt.Layout(tonumber(widgets.text:GetStringHeight()) or 80)
    frame:SetSize(layout.width, layout.height)
    for _, rect in ipairs(layout.rects) do
        local region = widgets[rect.name]
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", frame, "TOPLEFT", rect.left, -rect.top)
        region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
    end
    pcall(widgets.text.SetJustifyV, widgets.text, "TOP")
    Prompt.isAnswered = false
    frame:Show()
end

-- Whether now is a quiet moment for the question.
---@return boolean
function Prompt.IsQuiet()
    local Api = addon.Api
    local instance = Api.InInstance()
    return not Api.InCombat() and (instance == nil or instance == "none") and not addon.Duels.Busy()
end

-- Shows the question once, at the first quiet moment.
function Prompt.Look()
    if not addon.db or not addon.OutsideDuels.IsUnasked() then return end
    if widgets.frame and widgets.frame:IsShown() then return end
    if Prompt.IsQuiet() then Prompt.Show() return end
    C_Timer.After(Prompt.LOOK_EVERY, function() addon.Log.Protected("outside.prompt", "the question failed", Prompt.Look) end)
end

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "PLAYER_LOGIN")
events:SetScript("OnEvent", function()
    if not (C_Timer and C_Timer.After) then return end
    C_Timer.After(Prompt.FIRST_LOOK, function() addon.Log.Protected("outside.prompt", "the question failed", Prompt.Look) end)
end)
