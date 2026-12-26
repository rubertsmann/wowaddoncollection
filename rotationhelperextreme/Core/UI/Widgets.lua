-- Small UI building blocks shared by the window, the editor and the validation panel.
local _, addon = ...

local Widgets = {}
addon.Widgets = Widgets

local MENU_ROW = 18
local BACKDROP = { bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } }

Widgets.COLORS = { pass = "33ff33", fail = "ff5555", unknown = "ffcc00", off = "888888",
    live = "ffffff", timer = "66ddff", ["pre-combat"] = "99aaff", hidden = "ff9933",
    guess = "ff88cc" }

---@param color string|nil rrggbb
---@param text string
---@return string
function Widgets.Paint(color, text) return "|cff" .. (color or "ffffff") .. text .. "|r" end

-- A global frame name for this build (dev and live copies run side by side), e.g. "RotationHelperExtremeDevEditor".
---@param suffix string
---@return string
function Widgets.GlobalName(suffix) return (addon.NAME:gsub("[^%w]", "")) .. suffix end

---@param frame table
function Widgets.Backdrop(frame)
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
end

-- A movable panel with a title and a close button that Escape also closes.
---@param suffix string global name suffix
---@param width number
---@param height number
---@param title string
---@return table frame
function Widgets.Panel(suffix, width, height, title)
    local name = Widgets.GlobalName(suffix)
    local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    frame:SetSize(width, height)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    Widgets.Backdrop(frame)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.title:SetPoint("TOPLEFT", 12, -10)
    frame.title:SetText(title)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    tinsert(UISpecialFrames, name)
    frame:Hide()
    return frame
end

---@return table button
function Widgets.Button(parent, text, width, height, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, height or 22)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

---@return table check
function Widgets.Check(parent, onClick)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(22, 22)
    check:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    return check
end

---@param parent table
---@param size number
---@return table icon a frame with .texture and .key
function Widgets.Icon(parent, size)
    local icon = CreateFrame("Button", nil, parent)
    icon:SetSize(size, size)
    icon.texture = icon:CreateTexture(nil, "ARTWORK")
    icon.texture:SetAllPoints()
    icon.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon.key = icon:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    icon.key:SetPoint("TOPRIGHT", -2, -2)
    return icon
end

-- A small dot whose color shows a check or rule state.
---@return table texture
function Widgets.Dot(parent, size)
    local dot = parent:CreateTexture(nil, "OVERLAY")
    dot:SetSize(size, size)
    dot:SetTexture("Interface\\Buttons\\WHITE8x8")
    return dot
end

---@param dot table
---@param state string|nil pass, fail, unknown, off
function Widgets.SetDot(dot, state)
    local color = Widgets.COLORS[state or "off"] or Widgets.COLORS.off
    dot:SetVertexColor(tonumber(color:sub(1, 2), 16) / 255, tonumber(color:sub(3, 4), 16) / 255, tonumber(color:sub(5, 6), 16) / 255)
end

---@param value boolean|nil
---@return string state
function Widgets.StateOf(value)
    if value == true then return "pass" elseif value == false then return "fail" end
    return "unknown"
end

------------------------------------------------------------------ menu
local menu

local function menuButton(index)
    local button = CreateFrame("Button", nil, menu)
    button:SetHeight(MENU_ROW)
    button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.text:SetPoint("LEFT", 4, 0)
    button:SetPoint("TOPLEFT", 6, -6 - (index - 1) * MENU_ROW)
    return button
end

-- A list of choices under `owner`; a second click on the same owner closes it.
---@param owner table
---@param entries { text: string, func: function|nil, disabled: boolean|nil }[]
function Widgets.Menu(owner, entries)
    if not menu then
        menu = CreateFrame("Frame", Widgets.GlobalName("Menu"), UIParent, "BackdropTemplate")
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        Widgets.Backdrop(menu)
        menu:EnableMouse(true)
        menu.buttons = {}
        tinsert(UISpecialFrames, menu:GetName())
    end
    if menu:IsShown() and menu.owner == owner then menu:Hide(); return end
    menu.owner = owner
    local width = 80
    for index, entry in ipairs(entries) do
        local button = menu.buttons[index] or menuButton(index)
        menu.buttons[index] = button
        button.text:SetText(entry.disabled and Widgets.Paint(Widgets.COLORS.off, entry.text) or entry.text)
        button:SetEnabled(not entry.disabled)
        button:SetScript("OnClick", function()
            menu:Hide()
            if entry.func then entry.func() end
        end)
        width = math.max(width, button.text:GetStringWidth() + 16)
        button:Show()
    end
    for index = #entries + 1, #menu.buttons do menu.buttons[index]:Hide() end
    for index = 1, #entries do menu.buttons[index]:SetWidth(width) end
    menu:SetSize(width + 12, #entries * MENU_ROW + 12)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    menu:Show()
end

function Widgets.HideMenu() if menu then menu:Hide() end end

------------------------------------------------------------------ prompt
local prompt

-- Asks for one line of text; `onAccept` gets it (Enter or OK).
---@param title string
---@param default string|nil
---@param onAccept fun(text: string)
function Widgets.Prompt(title, default, onAccept)
    if not prompt then
        prompt = Widgets.Panel("Prompt", 300, 100, "")
        prompt:SetFrameStrata("FULLSCREEN_DIALOG")
        prompt.edit = CreateFrame("EditBox", nil, prompt, "InputBoxTemplate")
        prompt.edit:SetSize(260, 22)
        prompt.edit:SetPoint("TOP", 0, -34)
        prompt.edit:SetAutoFocus(true)
        prompt.edit:SetMaxLetters(addon.Store.MAX_NAME_LENGTH)
        local function accept()
            local text = prompt.edit:GetText()
            prompt:Hide()
            if prompt.onAccept then prompt.onAccept(text) end
        end
        prompt.edit:SetScript("OnEnterPressed", accept)
        prompt.edit:SetScript("OnEscapePressed", function() prompt:Hide() end)
        local ok = Widgets.Button(prompt, "OK", 80, 22, accept)
        ok:SetPoint("BOTTOMRIGHT", prompt, "BOTTOM", -4, 10)
        local cancel = Widgets.Button(prompt, "Cancel", 80, 22, function() prompt:Hide() end)
        cancel:SetPoint("BOTTOMLEFT", prompt, "BOTTOM", 4, 10)
    end
    prompt.title:SetText(title)
    prompt.onAccept = onAccept
    prompt.edit:SetText(default or "")
    prompt:Show()
    prompt.edit:SetFocus()
    prompt.edit:HighlightText()
end
