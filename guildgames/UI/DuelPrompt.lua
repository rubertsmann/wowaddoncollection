local addonName, addon = ...

-- The duel invite prompt: a small fixed frame at the top centre when a guild member invites me. The duel icon with a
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
DuelPrompt.PAUSE_ICON = "Interface\\TimeManager\\PauseButton"

-- The prompt's rectangles (pixels from its top left, y down).
---@return { width: number, height: number, rects: table[] }
function DuelPrompt.Layout()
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
    frame:SetScript("OnUpdate", function()
        local current = DuelPrompt.current
        if not current then return end
        local left = current.session:SecondsLeft(current.side, addon.Utility.Now())
        seconds:SetText(left and Format(Text["{seconds} s"], { seconds = math.ceil(left) }) or "")
    end)
    return frame
end

-- Shows the prompt for an invite my seat must answer (the "accept" prompt of Duels.LocalSeat).
---@param session DuelSessionObject
---@param side "a"|"b"
function DuelPrompt.Show(session, side)
    local remote = addon.DuelRemote.RemoteSeat(session)
    local inviter = remote and remote.opponent or "?"
    local frame = build()
    DuelPrompt.current = { session = session, side = side, name = addon.Utility.Escape(inviter), answered = false }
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
