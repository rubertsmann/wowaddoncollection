local addonName, addon = ...

-- The team pick of a companion duel: when my seat is asked to pick, the team dialog (UI/TeamDialog.lua, duel mode)
-- opens in its own window in the middle of the screen. Every change of my picks sends my count, Confirm sends the team
-- and locks the slots until the opponent's team is in; the window closes when the fight starts or the duel ends.
-- Cancel, Escape or closing the window ends the duel without a winner. When I play both sides (the dev build's "both")
-- side A picks first, then the same window asks for side B.
---@class DuelPickModule
local DuelPick = {}
addon.DuelPick = DuelPick

local Text, Format = addon.Text, addon.Locale.Format
local Duels = addon.Duels

---@type { session: DuelSessionObject, side: "a"|"b" }|nil
DuelPick.current = nil
---@type table<string, boolean> sides of mine asked to pick while the window shows the other one
DuelPick.waiting = {}
local closing = false

local SIDE_LETTERS = { a = "A", b = "B" }
local OTHER = { a = "b", b = "a" }

local host

local function buildHost()
    if host then return host end
    local frameName = addon.FRAME_PREFIX .. "DuelPick"
    host = CreateFrame("Frame", frameName, UIParent)
    DuelPick.host = host
    host:SetSize(addon.TeamDialog.WIDTH, addon.TeamDialog.HEIGHT)
    host:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    host:SetFrameStrata("DIALOG"); host:EnableMouse(true); host:Hide()
    table.insert(UISpecialFrames, frameName)
    local border = host:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetPoint("TOPLEFT", -2, 2); border:SetPoint("BOTTOMRIGHT", 2, -2); border:SetColorTexture(0.9, 0.3, 0.25, 0.6)
    -- closed without Cancel (Escape, a UI reset): the duel ends without a winner
    host:SetScript("OnHide", function() addon.Log.Protected("duel.pick.hide", "cancelling the duel failed", DuelPick.OnHostHidden) end)
    if not addon.TeamDialog.widgets.dialog then addon.TeamDialog.Build(host) end
    return host
end

-- The opponent of `side` as the dialog names them: the guild member (short name), the bot, or the other side.
---@param session DuelSessionObject
---@param side "a"|"b"
---@return string
function DuelPick.OpponentName(session, side)
    local seat = session.seats[OTHER[side]]
    if seat and seat.remote then
        local name = tostring(seat.opponent or "?")
        return addon.Utility.Escape(name:match("^([^%-]+)") or name)
    end
    if Duels.mySides[OTHER[side]] then return Format(Text["Side {side}"], { side = SIDE_LETTERS[OTHER[side]] }) end
    if seat and seat.name then return addon.Utility.Escape(seat.name) end   -- an NPC's bot seat
    return Text["Bot"]
end

---@param session DuelSessionObject
---@param side "a"|"b"
---@param action table
local function submit(session, side, action) return session:Submit(side, action, session.seats[side]) end

-- Closes the window without ending the duel.
function DuelPick.Close()
    closing = true
    if addon.TeamDialog.IsOpen() and addon.TeamDialog.state.request.mode == "duel" then addon.TeamDialog.Close() end
    if host then host:Hide() end
    closing = false
    DuelPick.current, DuelPick.waiting = nil, {}
end

-- Cancel, Escape: the duel ends from here without a winner.
function DuelPick.Cancel()
    local current = DuelPick.current
    DuelPick.Close()
    if current and current.session == Duels.session then Duels.End("abort") end
end

-- The window was hidden: by DuelPick.Close nothing more happens; otherwise (Escape, a UI reset) the duel ends.
function DuelPick.OnHostHidden()
    if closing or not DuelPick.current then return end
    DuelPick.Cancel()
end

-- Opens the pick of `side` in `session`.
---@param session DuelSessionObject
---@param side "a"|"b"
---@return boolean
function DuelPick.Open(session, side)
    buildHost()
    local opponent = DuelPick.OpponentName(session, side)
    local both = Duels.mySides.a and Duels.mySides.b
    DuelPick.current = { session = session, side = side }
    host:Show()
    local opened = addon.TeamDialog.Open({
        mode = "duel", host = host, slots = addon.Duel.TEAM_LIMIT, minimum = 1, stayOpen = true, wounds = session.npc ~= nil,
        opponent = opponent, sideBadge = both and SIDE_LETTERS[side] or nil,
        title = both and Format(Text["Team for side {side}"], { side = SIDE_LETTERS[side] }) or Text["Your duel team"],
        opponentStatus = function()
            local other = OTHER[side]
            return session.counts[other] or 0, session.teams[other] ~= nil
        end,
        secondsLeft = function() return session:SecondsLeft(side, addon.Utility.Now()) end,
        refusalText = function(reason)
            if reason == "team" then return Format(Text["Pick 1 to {count} different companions."], { count = addon.Duel.TEAM_LIMIT }) end
            if reason == "fainted" then return Text["A fainted companion cannot fight: heal it at an innkeeper."] end
            return addon.ArenaView.RefusalText(reason)
        end,
        onPicks = function(picks)
            if session.phase == "picking" and not session.teams[side] then submit(session, side, { k = "count", c = #picks }) end
        end,
        onConfirm = function(uids)
            if session.npc then
                for _, uid in ipairs(uids) do
                    if addon.Wounds.IsFainted(addon.AzeCaught.Companion(uid)) then return nil, "fainted" end
                end
            end
            local team, reason = addon.Duel.Team(uids)
            if not team then return nil, reason end
            session.myUids = session.myUids or {}   -- local only: who of mine fought (NPC duel rewards, wounds)
            session.myUids[side] = uids
            if session.npc then   -- local only: wounded companions start an NPC duel below full health
                session.startHealth = session.startHealth or {}
                session.startHealth[side] = addon.Wounds.StartShares(uids)
            end
            return submit(session, side, { k = "team", f = team })
        end,
        onCancel = function() DuelPick.Cancel() end,
    })
    if not opened then
        closing = true; host:Hide(); closing = false
        DuelPick.current = nil
        return false
    end
    addon.Log.Information("duel.pick", "the duel team pick opened", { id = session.id, side = side })
    return true
end

-- The window follows the session: closes when the fight starts or the duel ends, moves on to my other side once this
-- side's team is in, and redraws the opponent's dots.
function DuelPick.Update()
    local current = DuelPick.current
    if not current then return end
    local session = current.session
    if session ~= Duels.session or session.phase ~= "picking" then DuelPick.Close() return end
    if session.teams[current.side] then
        local other = OTHER[current.side]
        if DuelPick.waiting[other] and session:Needs()[other] == "pick" then
            DuelPick.waiting[other] = nil
            DuelPick.Open(session, other)
            return
        end
        addon.TeamDialog.state.locked = true
    end
    addon.TeamDialog.Refresh()
end

-- The "pick" prompt of my seat.
---@param session DuelSessionObject
---@param side "a"|"b"
function DuelPick.OnPrompt(session, side)
    if session ~= Duels.session or not Duels.mySides[side] then return end
    local current = DuelPick.current
    if current and current.session == session and current.side ~= side and not session.teams[current.side] then
        DuelPick.waiting[side] = true
        return
    end
    DuelPick.Open(session, side)
end

Duels.AddPromptHandler("pick", DuelPick.OnPrompt)
addon.Events.On("DUEL_ACTION", function() addon.Log.Protected("duel.pick.update", "the duel pick failed", DuelPick.Update) end)
addon.Events.On("DUEL_CHANGED", function() addon.Log.Protected("duel.pick.update", "the duel pick failed", DuelPick.Update) end)
