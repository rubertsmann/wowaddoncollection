local addonName, addon = ...

-- The duel invite prompt: a small fixed frame at the top centre when a guild member (or, when I allow it, a player of
-- another guild: then with their guild name and a Block icon) invites me. The duel icon with a
-- 30 s ring, the inviter's name (one line, truncated), Accept and Decline as icons; the sentence is the tooltip. A
-- pause icon next to the seconds says that combat pauses this duel (the inviter's choice).
-- Escape (or closing it any other way) declines. It closes by itself when the invite ends (the inviter cancelled or went
-- offline, the 30 s ran out).
---@class DuelPromptModule
local DuelPrompt = {}
addon.DuelPrompt = DuelPrompt

local Text, Format = addon.Text, addon.Locale.Format

DuelPrompt.WIDTH, DuelPrompt.HEIGHT = 220, 64
DuelPrompt.TOP_OFFSET = -120
DuelPrompt.ACCEPT_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"
DuelPrompt.DECLINE_ICON = "Interface\\RaidFrame\\ReadyCheck-NotReady"
DuelPrompt.OUTSIDE_WIDTH, DuelPrompt.OUTSIDE_HEIGHT = 252, 72
DuelPrompt.BLOCK_ICON = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
DuelPrompt.PAUSE_ICON = "Interface\\TimeManager\\PauseButton"

-- The prompt's rectangles (pixels from its top left, y down).
---@param isOutside? boolean the invite of a player outside my guild: a guild line and the Block icon
---@return { width: number, height: number, rects: table[] }
function DuelPrompt.Layout(isOutside)
    if isOutside then
        return { width = DuelPrompt.OUTSIDE_WIDTH, height = DuelPrompt.OUTSIDE_HEIGHT, rects = {
            { name = "icon", layer = "panel", left = 8, right = 48, top = 16, bottom = 56 },
            { name = "name", layer = "panel", left = 56, right = 160, top = 8, bottom = 24 },
            { name = "guild", layer = "panel", left = 56, right = 160, top = 28, bottom = 42 },
            { name = "seconds", layer = "panel", left = 56, right = 136, top = 46, bottom = 62 },
            { name = "pause", layer = "panel", left = 142, right = 158, top = 46, bottom = 62 },
            { name = "accept", layer = "panel", left = 164, right = 188, top = 24, bottom = 48 },
            { name = "decline", layer = "panel", left = 192, right = 216, top = 24, bottom = 48 },
            { name = "block", layer = "panel", left = 222, right = 244, top = 25, bottom = 47 },
        } }
    end
    return { width = DuelPrompt.WIDTH, height = DuelPrompt.HEIGHT, rects = {
        { name = "icon", layer = "panel", left = 8, right = 48, top = 12, bottom = 52 },
        { name = "name", layer = "panel", left = 56, right = 160, top = 14, bottom = 30 },
        { name = "seconds", layer = "panel", left = 56, right = 136, top = 34, bottom = 50 },
        { name = "pause", layer = "panel", left = 142, right = 158, top = 34, bottom = 50 },
        { name = "accept", layer = "panel", left = 164, right = 188, top = 20, bottom = 44 },
        { name = "decline", layer = "panel", left = 192, right = 216, top = 20, bottom = 44 },
    } }
end

local widgets = {}
DuelPrompt.widgets = widgets
---@type { session: DuelSessionObject, side: "a"|"b", name: string, answered: boolean }|nil
DuelPrompt.current = nil

local function place(region, rect)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", widgets.frame, "TOPLEFT", rect.left, -rect.top)
    region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
end

local function tooltip(owner, title, line)
    owner:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(title())
        if line then GameTooltip:AddLine(line(), 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

---@param accept boolean
function DuelPrompt.Answer(accept)
    local current = DuelPrompt.current
    if not current or current.answered then return end
    current.answered = true
    local session, side = current.session, current.side
    if session.phase == "invite" then
        local action = accept and { k = "accept" } or { k = "decline", why = "declined" }
        session:Submit(side, action, session.seats[side])
    end
    if widgets.frame then widgets.frame:Hide() end
end

local function invitedText()
    local current = DuelPrompt.current
    return Format(Text["{name} challenges you to a companion duel"], { name = current and current.name or "?" })
end

local function build()
    if widgets.frame then return widgets.frame end
    local layout = DuelPrompt.Layout()
    local rects = {}
    for _, rect in ipairs(layout.rects) do rects[rect.name] = rect end
    local frameName = addon.FRAME_PREFIX .. "DuelPrompt"
    local frame = CreateFrame("Frame", frameName, UIParent)
    frame:SetSize(layout.width, layout.height)
    frame:SetPoint("TOP", UIParent, "TOP", 0, DuelPrompt.TOP_OFFSET)
    frame:SetFrameStrata("DIALOG"); frame:EnableMouse(true); frame:Hide()
    table.insert(UISpecialFrames, frameName)
    widgets.frame = frame
    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(); background:SetColorTexture(0.05, 0.05, 0.07, 0.92)
    local icon = frame:CreateTexture(nil, "ARTWORK")
    place(icon, rects.icon)
    addon.UIHelpers.SetTextureOr(icon, addon.DuelInvite.ICON, addon.DuelInvite.FALLBACK)
    local iconArea = CreateFrame("Frame", nil, frame)
    place(iconArea, rects.icon)
    tooltip(iconArea, invitedText)
    local ok, ring = pcall(CreateFrame, "Cooldown", nil, frame, "CooldownFrameTemplate")
    if ok and ring then
        place(ring, rects.icon)
        pcall(ring.SetHideCountdownNumbers, ring, true)
        widgets.ring = ring
    end
    local name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    place(name, rects.name)
    name:SetJustifyH("LEFT"); pcall(name.SetWordWrap, name, false)
    local seconds = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    place(seconds, rects.seconds)
    seconds:SetJustifyH("LEFT"); pcall(seconds.SetWordWrap, seconds, false)
    local function iconButton(rect, path, accept, title)
        local button = CreateFrame("Button", nil, frame)
        place(button, rect)
        local texture = button:CreateTexture(nil, "ARTWORK")
        texture:SetAllPoints()
        addon.UIHelpers.SetTextureOr(texture, path, addon.DuelInvite.FALLBACK)
        button:SetScript("OnClick", function() addon.Log.Protected("duel.prompt.answer", "answering the duel failed", DuelPrompt.Answer, accept) end)
        tooltip(button, function() return title end, invitedText)
        return button
    end
    widgets.accept = iconButton(rects.accept, DuelPrompt.ACCEPT_ICON, true, Text["Accept"])
    widgets.decline = iconButton(rects.decline, DuelPrompt.DECLINE_ICON, false, Text["Decline"])
    widgets.name, widgets.seconds = name, seconds
    local pause = CreateFrame("Frame", nil, frame)
    place(pause, rects.pause)
    local pauseTexture = pause:CreateTexture(nil, "ARTWORK")
    pauseTexture:SetAllPoints()
    addon.UIHelpers.SetTextureOr(pauseTexture, DuelPrompt.PAUSE_ICON, { 0.9, 0.82, 0.3 })
    tooltip(pause, function() return Text["Combat pauses this duel"] end,
        function() return Text["While a player fights, the duel waits and goes on when both are out of combat."] end)
    widgets.pause = pause
    -- closed without an answer (Escape, a UI reset): that is a decline
    frame:SetScript("OnHide", function()
        addon.Log.Protected("duel.prompt.hide", "declining the duel failed", DuelPrompt.Answer, false)
    end)
    -- a player outside my guild: their guild and the Block icon
    local guild = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    guild:SetJustifyH("LEFT"); pcall(guild.SetWordWrap, guild, false); guild:SetTextColor(0.6, 0.8, 1)
    local block = CreateFrame("Button", nil, frame)
    local blockTexture = block:CreateTexture(nil, "ARTWORK")
    blockTexture:SetAllPoints()
    addon.UIHelpers.SetTextureOr(blockTexture, DuelPrompt.BLOCK_ICON, { 0.9, 0.3, 0.2 })
    block:SetScript("OnClick", function() addon.Log.Protected("duel.prompt.block", "blocking failed", DuelPrompt.Block) end)
    tooltip(block, function() return Text["Block player"] end,
        function() return Text["This player can never challenge you again. You can undo it in the AZEcaught options."] end)
    widgets.guild, widgets.block, widgets.icon, widgets.iconArea = guild, block, icon, iconArea
    frame:SetScript("OnUpdate", function()
        local current = DuelPrompt.current
        if not current then return end
        local left = current.session:SecondsLeft(current.side, addon.Utility.Now())
        seconds:SetText(left and Format(Text["{seconds} s"], { seconds = math.ceil(left) }) or "")
    end)
    return frame
end

-- Blocks the inviter; that declines the invite, and the prompt closes with it.
function DuelPrompt.Block()
    local current = DuelPrompt.current
    if current and not current.answered and current.session.outside then addon.Duels.Block(current.session.outside.name) end
end

-- Moves everything to its place for this kind of invite.
---@param outside { name: string, guild?: string }|nil
local function arrange(outside)
    local layout = DuelPrompt.Layout(outside ~= nil)
    widgets.frame:SetSize(layout.width, layout.height)
    for _, rect in ipairs(layout.rects) do
        if widgets[rect.name] then place(widgets[rect.name], rect) end
        if rect.name == "icon" then
            place(widgets.iconArea, rect)
            if widgets.ring then place(widgets.ring, rect) end
        end
    end
    widgets.guild:SetShown(outside ~= nil); widgets.block:SetShown(outside ~= nil)
    local guild = outside and outside.guild or ""
    widgets.guild:SetText(guild ~= "" and "<" .. addon.Utility.Escape(guild) .. ">" or Text["No guild"])
end

-- Shows the prompt for an invite my seat must answer (the "accept" prompt of Duels.LocalSeat).
---@param session DuelSessionObject
---@param side "a"|"b"
function DuelPrompt.Show(session, side)
    local remote = addon.DuelRemote.RemoteSeat(session)
    local inviter = remote and remote.opponent or "?"
    local frame = build()
    DuelPrompt.current = { session = session, side = side, name = addon.Utility.Escape(inviter), answered = false }
    arrange(session.outside)
    widgets.name:SetText(DuelPrompt.current.name)
    widgets.pause:SetShown(session.pause == true)
    if widgets.ring then pcall(widgets.ring.SetCooldown, widgets.ring, GetTime and GetTime() or 0, addon.DuelSession.TIMERS.accept) end
    frame:Show()
    addon.Api.PlaySoundNamed({ "READY_CHECK" })
    addon.Log.Information("duel.prompt", "the duel invite prompt was shown", { id = session.id })
end

-- The invite ended another way (cancelled, expired, the inviter left): the prompt closes without answering.
---@param session DuelSessionObject
function DuelPrompt.OnDuelChanged(session)
    local current = DuelPrompt.current
    if not current or current.answered then return end
    if session ~= current.session or session.phase ~= "invite" then
        current.answered = true
        if widgets.frame then widgets.frame:Hide() end
    end
end

addon.Duels.AddPromptHandler("accept", function(session, side) DuelPrompt.Show(session, side) end)
addon.Events.On("DUEL_CHANGED", function(session) DuelPrompt.OnDuelChanged(session) end)
