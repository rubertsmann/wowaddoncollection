local addonName, addon = ...

-- The duel button: a small crossed-swords icon right of a targeted guild member's or NPC's nameplate (or right of the
-- target frame when plates are off), to invite them to a companion duel or start one against the NPC. Whether it
-- shows, greys or hides comes from DuelSession.CanInvite (players) or NpcDuels.CanChallenge (NPCs, through
-- UI/NpcDuelButton.lua; can be turned off) with the facts read here every 0.5 s while I have a target; a greyed
-- button carries a badge for the reason, the sentence is in its tooltip. After a click it shows a 30 s ring until the answer; a refusal
-- leaves a badge for 3 s and one chat line.
---@class DuelInviteModule
local DuelInvite = {}
addon.DuelInvite = DuelInvite

local Text, Format = addon.Text, addon.Locale.Format

DuelInvite.SIZE = 20
DuelInvite.BADGE = 10
DuelInvite.GAP = 4                -- from the plate's (or target frame's) right edge
DuelInvite.REFRESH_SECONDS = 0.5
DuelInvite.RESULT_SECONDS = 3
DuelInvite.ICON = "Interface\\Icons\\Ability_DualWield"
DuelInvite.FALLBACK = "Interface\\Icons\\INV_Misc_QuestionMark"
-- the badge of a greyed button (reason from DuelSession.CanInvite) and of a refused invite
DuelInvite.BADGES = {
    offline = { path = "Interface\\FriendsFrame\\StatusIcon-Offline" },
    combat = { path = "Interface\\Icons\\Ability_DualWield", color = { 1, 0.2, 0.15 } },
    range = { path = "Interface\\Icons\\Ability_Rogue_Sprint" },
    version = { path = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew", color = { 1, 0.25, 0.2 } },
    companions = { path = "Interface\\Icons\\INV_Box_PetCarrier_01" },
    companion = { path = "Interface\\Icons\\INV_Box_PetCarrier_01" },
    team = { path = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew", color = { 1, 0.82, 0.2 } },
    declined = { path = "Interface\\RaidFrame\\ReadyCheck-NotReady" },
    busy = { path = "Interface\\RaidFrame\\ReadyCheck-NotReady" },
    expired = { path = "Interface\\RaidFrame\\ReadyCheck-Waiting" },
}
DuelInvite.REFUSALS = { declined = true, busy = true, version = true, expired = true }

-- The button's rectangles (pixels from its top left, y down): the icon and, one layer up, the badge in its bottom right
-- corner. `gap` is the distance to the anchor's right edge.
---@return { width: number, height: number, gap: number, rects: table[] }
function DuelInvite.Layout()
    local size, badge = DuelInvite.SIZE, DuelInvite.BADGE
    return { width = size, height = size, gap = DuelInvite.GAP, rects = {
        { name = "icon", layer = "button", left = 0, right = size, top = 0, bottom = size },
        { name = "badge", layer = "badge", left = size - badge, right = size, top = size - badge, bottom = size },
    } }
end

local widgets = {}
DuelInvite.widgets = widgets
---@type { id: string, name: string }|nil my invite still waiting for an answer
DuelInvite.pending = nil
---@type { reason: string, untilTime: number }|nil the badge of the last refusal
DuelInvite.result = nil

---@param texture table
---@param badge { path: string, color?: number[] }
local function paintBadge(texture, badge)
    addon.UIHelpers.SetTextureOr(texture, badge.path, DuelInvite.FALLBACK)
    local color = badge.color or { 1, 1, 1 }
    texture:SetVertexColor(color[1], color[2], color[3], 1)
end

local function showTooltip(button)
    if not GameTooltip then return end
    if button.npc then
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        addon.NpcDuelButton.FillTooltip(button.npc, button.reason)
        GameTooltip:Show()
        return
    end
    if not button.targetName then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(Format(Text["Challenge {name} to a companion duel"], { name = addon.Utility.Escape(button.targetName) }))
    if button.isOutsider then
        GameTooltip:AddLine(button.guild ~= "" and "<" .. addon.Utility.Escape(button.guild) .. ">" or Text["No guild"], 0.6, 0.8, 1)
        if addon.OutsideDuels.IsRewardOpen(addon.Utility.Now()) then
            GameTooltip:AddLine(Format(Text["The first win of the day against another guild pays {coins}."],
                { coins = addon.Model.MoneyText(addon.OutsideDuels.REWARD) }), 0.4, 1, 0.4, true)
        end
    end
    local lines = {
        offline = Text["They are offline."],
        combat = Text["Not while either of you is in combat."],
        range = Text["Too far away: come closer (about 28 yards)."],
        version = Text["They run another GuildGames version: both need the same one."],
        companions = Text["Both of you need at least one companion."],
    }
    local reason = button.reason
    if button.pendingShown then GameTooltip:AddLine(Text["Waiting for the answer..."], 1, 1, 1, true)
    elseif reason and lines[reason] then GameTooltip:AddLine(lines[reason], 1, 0.4, 0.3, true) end
    GameTooltip:Show()
end

local function build()
    if widgets.button then return widgets.button end
    local layout = DuelInvite.Layout()
    local rects = {}
    for _, rect in ipairs(layout.rects) do rects[rect.name] = rect end
    local button = CreateFrame("Button", addon.FRAME_PREFIX and (addon.FRAME_PREFIX .. "DuelInvite") or nil, UIParent)
    button:SetSize(layout.width, layout.height); button:SetFrameStrata("MEDIUM"); button:Hide()
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", rects.icon.left, -rects.icon.top)
    icon:SetSize(rects.icon.right - rects.icon.left, rects.icon.bottom - rects.icon.top)
    addon.UIHelpers.SetTextureOr(icon, DuelInvite.ICON, DuelInvite.FALLBACK)
    local badge = button:CreateTexture(nil, "OVERLAY")
    badge:SetPoint("TOPLEFT", rects.badge.left, -rects.badge.top)
    badge:SetSize(rects.badge.right - rects.badge.left, rects.badge.bottom - rects.badge.top)
    badge:Hide()
    -- the 30 s ring while my invite waits (a cooldown swipe over the icon)
    local ok, ring = pcall(CreateFrame, "Cooldown", nil, button, "CooldownFrameTemplate")
    if ok and ring then
        ring:SetAllPoints(icon)
        pcall(ring.SetHideCountdownNumbers, ring, true)
        ring:Hide()
    else
        ring = nil
    end
    button:SetScript("OnClick", function(self)
        addon.Log.Protected("duel.invite.click", "the duel invite failed", DuelInvite.Click, self)
    end)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    widgets.button, widgets.icon, widgets.badge, widgets.ring = button, icon, badge, ring
    return button
end

-- Whether the targeted player surely belongs to another guild (or none): a guild name the client has not loaded yet is
-- no proof.
---@param player table Api.PlayerFacts
---@return boolean
function DuelInvite.IsOutsider(player)
    if player.inMyGuild or (player.guild ~= "" and addon.Duels.IsSameGuild(player.exactName, player.guild)) then return false end
    if addon.Duels.IsSameGuild(player.exactName, nil) or (addon.Communication.roster or {})[player.name] then return false end
    return player.guild ~= "" or player.inMyGuild == false or not addon.Api.GuildName("player")
end

-- The facts about a player outside my guild; asks them whether they take duels when I do not know it yet.
---@param facts DuelInviteFacts
---@param player table Api.PlayerFacts
---@return string|nil name nil: no duel button for them
local function outsiderFacts(facts, player)
    local OutsideDuels, name = addon.OutsideDuels, player.exactName
    if not OutsideDuels.IsOn() or not name or not DuelInvite.IsOutsider(player) then return nil end
    if not facts.friendly or OutsideDuels.IsBlocked(name) or addon.Api.IsIgnored(name) then return nil end
    local seen = OutsideDuels.Seen(name, addon.Utility.Now())
    if not seen then
        if not facts.meInCombat and not facts.targetInCombat then addon.OutsideChannel.Ask(name) end
        return nil
    end
    facts.isOutsider, facts.online = true, player.connected ~= false
    facts.sameVersion, facts.theirCompanions = seen.ver == addon.VERSION, seen.c
    return name
end

-- The facts about my target for DuelSession.CanInvite, and the target's name (canonical; exact for an outsider).
---@return DuelInviteFacts facts
---@return string|nil name
---@return string|nil guild an outsider's guild name, "" without one
function DuelInvite.Facts()
    local Api = addon.Api
    local meInCombat = Api.InCombat()
    local player = Api.PlayerFacts("target", meInCombat)
    local facts = { isPlayer = player.isPlayer, isMe = player.isMe, friendly = player.friendly, meInCombat = meInCombat,
        targetInCombat = player.inCombat, inRange = player.inRange, instance = Api.InInstance(),
        duelOpen = addon.Duels.Busy(), myCompanions = addon.Utility.Count(addon.AzeCaught.State().roster),
        isGuildMember = false, sameVersion = false }
    local name = player.name
    if player.isPlayer and name then
        local roster = addon.Communication.roster or {}
        facts.isGuildMember = roster[name] ~= nil
        facts.online = player.connected == false and false or Api.IsOnline(name)
        local records = addon.Games.AllRecords()
        facts.sameVersion = addon.Arena.SameVersion(records, name)
        local gameRecord = records[name]
        local caught = type(gameRecord) == "table" and gameRecord.caught
        facts.theirCompanions = type(caught) == "table" and tonumber(caught.rc) or nil
        if not facts.isGuildMember then
            local outsider = outsiderFacts(facts, player)
            if outsider then return facts, outsider, player.guild end
        end
    end
    return facts, name
end

-- Puts the button right of the target's nameplate, else right of the target frame. False when neither is there.
---@param button table
---@return boolean
local function anchor(button)
    local plate = addon.Api.NamePlateFor("target")
    local target = plate or addon.Api.TargetFrameAnchor()
    if not target then return false end
    local ok = pcall(function()
        button:ClearAllPoints()
        button:SetPoint("LEFT", target, "RIGHT", DuelInvite.GAP, 0)
    end)
    button.onPlate = plate ~= nil
    return ok
end

-- The NPC path: shows, greys or hides the button for a targeted NPC (NpcDuels.CanChallenge). False when my target is
-- no NPC (the player path decides then).
---@param button table
---@return boolean
local function refreshNpc(button)
    local NpcDuelButton = addon.NpcDuelButton
    local facts = NpcDuelButton.Facts()
    if not facts.npc then
        NpcDuelButton.Forget()
        button.npc = nil
        return false
    end
    local state, reason = addon.NpcDuels.CanChallenge(facts)
    local npc = state ~= "hidden" and NpcDuelButton.Target(facts.npc, reason) or nil
    button.npc, button.targetName, button.pendingShown = npc, nil, false
    if not npc or not anchor(button) then
        button:Hide()
        return true
    end
    button.reason, button.state = reason, state
    local badge = state == "grey" and DuelInvite.BADGES[reason]
    if badge then paintBadge(widgets.badge, badge); widgets.badge:Show() else widgets.badge:Hide() end
    widgets.icon:SetDesaturated(state == "grey")
    widgets.icon:SetAlpha(state == "grey" and 0.6 or 1)
    button:Show()
    return true
end

-- Shows, greys or hides the button for my current target.
function DuelInvite.Refresh()
    if not addon.db then return end
    local button = build()
    if refreshNpc(button) then return end
    local facts, name, guild = DuelInvite.Facts()
    button.isOutsider, button.guild = facts.isOutsider == true, guild or ""
    local pending = DuelInvite.pending
    local pendingHere = pending ~= nil and name == pending.name and addon.Duels.Busy()
    local state, reason = addon.DuelSession.CanInvite(facts)
    if pendingHere then state, reason = "pending", nil end
    if state == "hidden" or not anchor(button) then
        button:Hide()
        return
    end
    button.targetName, button.reason, button.state, button.pendingShown = name, reason, state, state == "pending"
    local result = DuelInvite.result
    local now = GetTime and GetTime() or 0
    if result and result.untilTime <= now then DuelInvite.result, result = nil, nil end
    local badgeKey = (result and result.name == name and result.reason) or (state == "grey" and reason) or nil
    if badgeKey and DuelInvite.BADGES[badgeKey] then
        paintBadge(widgets.badge, DuelInvite.BADGES[badgeKey])
        widgets.badge:Show()
    else
        widgets.badge:Hide()
    end
    widgets.icon:SetDesaturated(state == "grey")
    widgets.icon:SetAlpha(state == "grey" and 0.6 or 1)
    button:Show()
end

-- Click: invites the target when the button is ready.
---@param button table
function DuelInvite.Click(button)
    if button.npc then
        if button.state == "ready" then addon.NpcDialogueView.Open(button.npc) end
        return
    end
    if button.state ~= "ready" or not button.targetName then return end
    local session, reason
    if button.isOutsider then
        session, reason = addon.Duels.InviteOutside(button.targetName, button.guild, addon.Duels.LocalSeat())
    else
        session, reason = addon.Duels.Invite(button.targetName, addon.Duels.LocalSeat())
    end
    if not session then
        addon.Print(Format(Text["{name} is busy."], { name = addon.Utility.Escape(button.targetName) }))
        addon.Log.Information("duel.invite", "a duel invite could not start", { reason = tostring(reason) })
        return
    end
    DuelInvite.pending = { id = session.id, name = button.targetName }
    if widgets.ring then
        pcall(widgets.ring.SetCooldown, widgets.ring, GetTime and GetTime() or 0, addon.DuelSession.TIMERS.accept)
        widgets.ring:Show()
    end
    DuelInvite.Refresh()
end

-- The answer to my invite: a refusal leaves a badge and a chat line; any end of the invite clears the ring.
---@param session DuelSessionObject
function DuelInvite.OnDuelChanged(session)
    local pending = DuelInvite.pending
    if not pending or session.id ~= pending.id or session.phase == "invite" then return end
    DuelInvite.pending = nil
    if widgets.ring then widgets.ring:Hide() end
    if session.phase == "ended" and DuelInvite.REFUSALS[session.why] then
        local name = addon.Utility.Escape(pending.name)
        local lines = {
            version = Text["{name} runs another GuildGames version."],
            busy = Text["{name} is busy."],
            declined = Text["{name} declined the duel."],
            expired = Text["{name} did not answer."],
        }
        addon.Print(Format(lines[session.why], { name = name }))
        DuelInvite.result = { name = pending.name, reason = session.why,
            untilTime = (GetTime and GetTime() or 0) + DuelInvite.RESULT_SECONDS }
    end
    DuelInvite.Refresh()
end

addon.Events.On("DUEL_CHANGED", function(session) DuelInvite.OnDuelChanged(session) end)
addon.Events.On("OUTSIDE_SEEN", function() addon.Log.Protected("duel.invite.refresh", "the duel button failed", DuelInvite.Refresh) end)

-- refreshed on target, plate and combat changes and every 0.5 s while I have a target (range, the roster, records)
local eventFrame = CreateFrame("Frame")
for _, gameEvent in ipairs({ "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    pcall(eventFrame.RegisterEvent, eventFrame, gameEvent)
end
eventFrame:SetScript("OnEvent", function(_, gameEvent, unit)
    if (gameEvent == "NAME_PLATE_UNIT_ADDED" or gameEvent == "NAME_PLATE_UNIT_REMOVED") and not addon.Api.UnitIsTarget(unit) then return end
    addon.Log.Protected("duel.invite.refresh", "the duel button failed", DuelInvite.Refresh)
end)
local sinceRefresh = 0
eventFrame:SetScript("OnUpdate", function(_, elapsedSeconds)
    sinceRefresh = sinceRefresh + elapsedSeconds
    if sinceRefresh < DuelInvite.REFRESH_SECONDS then return end
    sinceRefresh = 0
    if not (widgets.button and widgets.button:IsShown()) and not (UnitExists and UnitExists("target")) then return end
    addon.Log.Protected("duel.invite.refresh", "the duel button failed", DuelInvite.Refresh)
end)
