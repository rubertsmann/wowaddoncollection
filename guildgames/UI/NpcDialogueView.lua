local addonName, addon = ...

-- The NPC dialogue window: a small window at the top centre. The NPC's round portrait, its name and one page of what it
-- says; the next-page arrow until the last page, which offers my replies (one or two). It shows a conversation
-- (OpenConversation): the NPC duel dialogue (Open, a click on the NPC duel icon: fight or leave) and the innkeeper's
-- (UI/InnkeeperTab.lua). Escape, the close button and entering combat close it, which is leaving. After healing at an
-- innkeeper it plays the healing parade (Parade): each healed companion lies in the portrait, then gets up.
---@class NpcDialogueViewModule
local NpcDialogueView = {}
addon.NpcDialogueView = NpcDialogueView

local Text = addon.Text

NpcDialogueView.WIDTH, NpcDialogueView.HEIGHT = 380, 176
NpcDialogueView.TOP_OFFSET = -140
NpcDialogueView.FIGHT_COLOR = { 1, 0.82, 0 }
NpcDialogueView.LEAVE_COLOR = { 0.75, 0.75, 0.75 }
NpcDialogueView.HEAL_BURST_COLOR = { 0.4, 1, 0.5 }

-- The window's rectangles (pixels from its top left, y down).
---@return { width: number, height: number, rects: table[] }
function NpcDialogueView.Layout()
    return { width = NpcDialogueView.WIDTH, height = NpcDialogueView.HEIGHT, rects = {
        { name = "portrait", layer = "panel", left = 10, right = 74, top = 10, bottom = 74 },
        { name = "pages", layer = "panel", left = 10, right = 74, top = 82, bottom = 98 },
        { name = "name", layer = "panel", left = 82, right = 340, top = 10, bottom = 28 },
        { name = "close", layer = "panel", left = 348, right = 370, top = 8, bottom = 30 },
        { name = "text", layer = "panel", left = 82, right = 370, top = 34, bottom = 126 },
        { name = "fight", layer = "panel", left = 82, right = 340, top = 130, bottom = 148 },
        { name = "leave", layer = "panel", left = 82, right = 340, top = 150, bottom = 168 },
        { name = "next", layer = "panel", left = 346, right = 370, top = 140, bottom = 164 },
    } }
end

local widgets = {}
NpcDialogueView.widgets = widgets
---@class DialogueReply
---@field id string handed to the conversation's onReply
---@field text string
---@field style "fight"|"leave" the row colour

---@class DialogueConversation
---@field npc DialogNpc|table who talks: { npc, name, display }
---@field pages string[] filled, escaped pages
---@field replies DialogueReply[] one or two, shown on the last page
---@field onReply? fun(id: string): any called after the window closed; its result is Reply's

---@type { npc: table, conversation: DialogueConversation, page: integer, built?: NpcDialogueBuilt, parade?: table, token?: integer }|nil
NpcDialogueView.current = nil
local paradeToken = 0

local function place(region, rect)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", widgets.frame, "TOPLEFT", rect.left, -rect.top)
    region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
end

-- Shows the current page: its text, "2/3", the arrow before the last page, the replies on it.
function NpcDialogueView.Render()
    local current = NpcDialogueView.current
    if not (current and widgets.frame) or current.parade then return end
    local pages, replies = current.conversation.pages, current.conversation.replies or {}
    local last = current.page >= #pages
    widgets.text:SetText(pages[current.page] or "")
    widgets.pages:SetText(("%d/%d"):format(current.page, #pages))
    widgets.pages:Show()
    widgets.next:SetShown(not last)
    for index, row in ipairs(widgets.replies) do
        local reply = replies[index]
        row:SetShown(last and reply ~= nil)
        if reply then
            local color = reply.style == "fight" and NpcDialogueView.FIGHT_COLOR or NpcDialogueView.LEAVE_COLOR
            row.reply = reply.id
            row.label:SetText("> " .. reply.text)
            row.label:SetTextColor(color[1], color[2], color[3])
        end
    end
end

-- The next page (nothing on the last one).
function NpcDialogueView.Next()
    local current = NpcDialogueView.current
    if not current or current.parade or current.page >= #current.conversation.pages then return end
    current.page = current.page + 1
    NpcDialogueView.Render()
end

-- My reply `id`: the window closes, then the conversation's onReply runs (the duel's "fight" starts the duel; any other
-- reply of it only closes). Also how the close button, Escape, combat and a skipped parade end it ("leave").
---@param id string
---@return any result of onReply (false when there is none)
function NpcDialogueView.Reply(id)
    local current = NpcDialogueView.current
    NpcDialogueView.current = nil
    if widgets.frame then widgets.frame:Hide() end
    local onReply = current and current.conversation.onReply
    if not onReply then return false end
    local result = onReply(id)
    return result or false
end

local function replyButton(rect)
    local button = CreateFrame("Button", nil, widgets.frame)
    place(button, rect)
    local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetAllPoints(); label:SetJustifyH("LEFT"); pcall(label.SetWordWrap, label, false)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(); highlight:SetColorTexture(1, 1, 1, 0.08)
    button:SetScript("OnClick", function(self)
        addon.Log.Protected("npcDialogue.reply", "the dialogue reply failed", NpcDialogueView.Reply, self.reply or "leave")
    end)
    button.label = label
    return button
end

local function iconButton(rect, kind, title, onClick)
    local button = addon.UI.Widgets.CreateIconButton(widgets.frame, kind, rect.right - rect.left, title, onClick)
    place(button, rect)
    return button
end

local function build()
    if widgets.frame then return widgets.frame end
    local rects = {}
    for _, rect in ipairs(NpcDialogueView.Layout().rects) do rects[rect.name] = rect end
    local frameName = addon.FRAME_PREFIX .. "NpcDialogue"
    local frame = CreateFrame("Frame", frameName, UIParent)
    frame:SetSize(NpcDialogueView.WIDTH, NpcDialogueView.HEIGHT)
    frame:SetPoint("TOP", UIParent, "TOP", 0, NpcDialogueView.TOP_OFFSET)
    frame:SetFrameStrata("DIALOG"); frame:EnableMouse(true); frame:Hide()
    table.insert(UISpecialFrames, frameName)
    widgets.frame = frame
    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(); background:SetColorTexture(0.05, 0.05, 0.07, 0.92)
    addon.UIHelpers.AddBorder(frame, { 0.55, 0.45, 0.25, 0.9 }, 0)
    local size = rects.portrait.right - rects.portrait.left
    local portrait = addon.PetView.Portrait(frame, size, { area = "dialogue" })
    portrait.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", rects.portrait.left, -rects.portrait.top)
    widgets.portrait = portrait
    local pages = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    place(pages, rects.pages); pages:SetJustifyH("CENTER"); pcall(pages.SetWordWrap, pages, false)
    local name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    place(name, rects.name); name:SetJustifyH("LEFT"); pcall(name.SetWordWrap, name, false)
    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    place(text, rects.text); text:SetJustifyH("LEFT"); text:SetJustifyV("TOP"); pcall(text.SetWordWrap, text, true)
    widgets.pages, widgets.name, widgets.text = pages, name, text
    widgets.replies = { replyButton(rects.fight), replyButton(rects.leave) }
    widgets.fight, widgets.leave = widgets.replies[1], widgets.replies[2]
    widgets.next = iconButton(rects.next, "nextpage", Text["Next"], function()
        addon.Log.Protected("npcDialogue.next", "the next dialogue page failed", NpcDialogueView.Next)
    end)
    widgets.close = iconButton(rects.close, "decline", Text["Close"], function()
        addon.Log.Protected("npcDialogue.close", "closing the dialogue failed", NpcDialogueView.Reply, "leave")
    end)
    -- closed any other way (Escape, a UI reset): that is leaving
    frame:SetScript("OnHide", function() NpcDialogueView.current = nil end)
    -- a click anywhere on the window skips the healing parade
    frame:SetScript("OnMouseDown", function()
        local current = NpcDialogueView.current
        if current and current.parade then NpcDialogueView.Reply("leave") end
    end)
    pcall(frame.RegisterEvent, frame, "PLAYER_REGEN_DISABLED")
    frame:SetScript("OnEvent", function() if frame:IsShown() then NpcDialogueView.Reply("leave") end end)
    return frame
end

-- Opens `conversation` from its first page; `built` is kept for the NPC duel dialogue.
---@param conversation DialogueConversation
---@param built? NpcDialogueBuilt
function NpcDialogueView.OpenConversation(conversation, built)
    local frame = build()
    local npc = conversation.npc
    paradeToken = paradeToken + 1
    NpcDialogueView.current = { npc = npc, conversation = conversation, page = 1, built = built }
    widgets.name:SetText(addon.Utility.Escape(npc.name or "?"))
    widgets.portrait.view.Show({ npc = npc.npc, disp = npc.display })
    NpcDialogueView.Render()
    frame:Show()
    addon.Api.PlaySoundNamed({ "IG_QUEST_LIST_OPEN" })
end

-- Opens the dialogue with `npc` (the NPC of the duel icon): its dialogue of this meeting, from the first page.
---@param npc DialogNpc
function NpcDialogueView.Open(npc)
    local NpcDuels, NpcDialogue = addon.NpcDuels, addon.NpcDialogue
    local team = NpcDuels.Team(npc, addon.CreatureLibrary.clientLocale)
    local built = NpcDialogue.Build(npc, team, addon.Utility.Me(), NpcDialogue.Seed(npc.npc, NpcDuels.Record(npc.npc).f))
    NpcDialogueView.OpenConversation({ npc = npc, pages = built.pages,
        replies = { { id = "fight", text = built.fight, style = "fight" }, { id = "leave", text = built.leave, style = "leave" } },
        onReply = function(id)
            if id ~= "fight" then return false end
            local started = addon.NpcDuelButton.Start(npc)
            addon.DuelInvite.Refresh()
            return started
        end }, built)
    addon.Log.Information("npc.dialogue", "an NPC dialogue opened", { npc = npc.npc, special = built.special, pages = #built.pages })
end

------------------------------------------------------------------ the healing parade

local function after(seconds, callback)
    if C_Timer and C_Timer.After then C_Timer.After(seconds, callback) end
end

-- The parade's next companion: it lies in the portrait, gets up after Innkeeper.RISE_SECONDS (a celebration, else its
-- idle pose) with green sparkles, and the next one follows after Innkeeper.PARADE_SECONDS; after the last the window
-- closes. A step of an older parade (closed, skipped, another conversation) does nothing.
---@param token integer
---@return boolean stepped
function NpcDialogueView.ParadeStep(token)
    local current = NpcDialogueView.current
    if not (current and current.parade and current.token == token and widgets.frame and widgets.frame:IsShown()) then return false end
    local Innkeeper, parade = addon.Innkeeper, current.parade
    current.step = (current.step or 0) + 1
    local companion = parade.steps[current.step]
    if not companion then
        NpcDialogueView.Reply("leave")
        return false
    end
    local view = widgets.portrait.view
    view.Show(companion)
    view.Play("dead", { restart = true })
    local name = addon.Utility.Escape(addon.AzeCaught.ShownName(companion))
    local text = Text["{name} is rested."]:gsub("{name}", function() return name end)
    if current.step == #parade.steps and parade.more > 0 then
        text = text .. "\n" .. Text["And {count} more."]:gsub("{count}", tostring(parade.more))
    end
    widgets.text:SetText(text)
    local step = current.step
    after(Innkeeper.RISE_SECONDS, function()
        local now = NpcDialogueView.current
        if not (now and now.token == token and now.step == step) then return end
        view.Play("cheer", { restart = true })
        addon.Animate.Burst("dialogue:heal", widgets.frame, widgets.portrait.frame, 0, -10,
            { count = 16, color = NpcDialogueView.HEAL_BURST_COLOR, speed = 70, gravity = -40, duration = 0.8, size = 10 })
    end)
    after(Innkeeper.PARADE_SECONDS, function() NpcDialogueView.ParadeStep(token) end)
    return true
end

-- Plays the healing parade of `parade` (Innkeeper.Parade) in the window, with `npc` (the innkeeper) as its title. An
-- empty parade closes the window.
---@param npc table
---@param parade { steps: table[], more: integer }
---@return integer token
function NpcDialogueView.Parade(npc, parade)
    local frame = build()
    paradeToken = paradeToken + 1
    NpcDialogueView.current = { npc = npc, conversation = { npc = npc, pages = {}, replies = {} }, page = 1, parade = parade,
        token = paradeToken, step = 0 }
    widgets.name:SetText(addon.Utility.Escape(npc.name or "?"))
    widgets.next:Hide(); widgets.pages:Hide()
    for _, row in ipairs(widgets.replies) do row:Hide() end
    frame:Show()
    NpcDialogueView.ParadeStep(paradeToken)
    return paradeToken
end
