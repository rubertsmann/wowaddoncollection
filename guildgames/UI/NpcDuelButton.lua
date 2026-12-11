local addonName, addon = ...

-- The Duel button on NPC dialog windows (gossip, quest, vendor, trainer): an icon just outside the window's right
-- edge (never over the game's own buttons). Its tooltip shows the NPC's team, my record against it and the reward;
-- a click starts the duel (Duels.StartNpc). At the duel's end the record is counted and the first win rewarded
-- (Core/Minigames/NpcDuels.lua). Placed from NpcDuelButton.Layout.
---@class NpcDuelButtonModule
local NpcDuelButton = {}
addon.NpcDuelButton = NpcDuelButton
local Text, Format = addon.Text, addon.Locale.Format

NpcDuelButton.ICON = "Interface\\Icons\\Ability_DualWield"
NpcDuelButton.SIZE = 34
-- the dialog windows, in the order they are checked (the trainer's loads on demand)
NpcDuelButton.FRAMES = { "GossipFrame", "QuestFrame", "MerchantFrame", "ClassTrainerFrame" }
local SHOW_EVENTS = { "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "MERCHANT_SHOW", "TRAINER_SHOW" }
local CLOSE_EVENTS = { "GOSSIP_CLOSED", "QUEST_FINISHED", "MERCHANT_CLOSED", "TRAINER_CLOSED" }

local button, current   -- the button; the dialog NPC it is shown for

-- The button's place beside a dialog window of `frameWidth` (pixels from the window's top left): outside its right
-- edge, below the title row.
---@param frameWidth number
---@return { left: number, top: number, right: number, bottom: number }
function NpcDuelButton.Layout(frameWidth)
    local left, top = frameWidth + 4, 28
    return { left = left, top = top, right = left + NpcDuelButton.SIZE, bottom = top + NpcDuelButton.SIZE }
end

-- Why the duel cannot start, as text.
---@param reason string|nil
---@return string
function NpcDuelButton.RefusalText(reason)
    if reason == "companion" then return Text["Catch a companion first."] end
    if reason == "combat" then return Text["Not in combat."] end
    if reason == "busy" then return Text["A duel or a game is running."] end
    if reason == "team" then return Text["No creatures for a team in this version."] end
    return Text["Only NPCs can be challenged."]
end

---@return table|nil frame the dialog window shown now
local function shownFrame()
    for _, name in ipairs(NpcDuelButton.FRAMES) do
        local frame = rawget(_G, name)
        if type(frame) == "table" and frame.IsShown and frame:IsShown() then return frame end
    end
    return nil
end

local function context()
    return { fighters = #addon.Duels.MyFighters(), busy = addon.Duels.Occupied(), combat = addon.Api.InCombat() }
end

-- The tooltip lines for `npc`: its team, my record, the reward, why not (pure, for the tooltip and the tests).
---@param npc DialogNpc
---@param reason string|nil
---@return { text: string, color?: number[] }[]
function NpcDuelButton.TooltipLines(npc, reason)
    local NpcDuels, DuelAbilities = addon.NpcDuels, addon.DuelAbilities
    local lines = {}
    local team = NpcDuels.Team(npc, addon.CreatureLibrary.clientLocale)
    local tier = NpcDuels.Tier(npc)
    if tier ~= "normal" then   -- the tier, its boost, a boss fighting last in its own team
        local tierText = tier == "boss" and Text["Boss"] or tier == "rare" and Text["Rare"] or Text["Elite"]
        lines[#lines + 1] = { text = Format(Text["{tier}: elite creatures, +{levels} arena levels"], { tier = tierText,
            levels = NpcDuels.BOOST[tier] }), color = { 1, 0.5, 0 } }
        if team[#team] and team[#team].npc == npc.npc then
            lines[#lines + 1] = { text = Text["Fights last in its own team."], color = { 1, 0.5, 0 } }
        end
    end
    local DuelLevel = addon.Arena.DuelLevel
    local lowest, highest = math.huge, 0
    for _, fighter in ipairs(team) do lowest, highest = math.min(lowest, DuelLevel(fighter)), math.max(highest, DuelLevel(fighter)) end
    if #team > 0 then
        lines[#lines + 1] = { text = Format(Text["Team: {count} creatures, DLvl {low}-{high}"], { count = #team, low = lowest, high = highest }) }
        for _, fighter in ipairs(team) do
            local typeKey = DuelAbilities.TypeName(fighter.ty)
            lines[#lines + 1] = { text = ("  %s (%s) %s"):format(addon.Utility.Escape(fighter.n),
                Format(Text["DLvl {n}"], { n = DuelLevel(fighter) }),
                typeKey and DuelAbilities.TYPE_TEXTS[typeKey] or ""), color = { 0.85, 0.85, 0.85 } }
        end
    end
    local record = NpcDuels.Record(npc.npc)
    lines[#lines + 1] = { text = Format(Text["Met {found} times, won {won}, lost {lost}"], { found = record.f, won = record.w, lost = record.l }),
        color = { 0.7, 0.7, 0.7 } }
    local boss = tier == "boss"
    if NpcDuels.Rewarded(npc.npc) then
        lines[#lines + 1] = { text = Text["Reward taken: further wins count, but pay nothing."], color = { 0.6, 0.6, 0.6 } }
    else
        local coins = addon.Model.MoneyText(NpcDuels.RewardCoins(npc))
        lines[#lines + 1] = { text = Format(boss and Text["First win: {coins}, XP for your team and its trophy (once)."]
            or Text["First win: {coins} and XP for your team (once)."], { coins = coins }), color = { 0.4, 1, 0.4 } }
    end
    if boss and NpcDuels.HasTrophy(npc.npc) then
        lines[#lines + 1] = { text = Text["Trophy won."], color = { 1, 0.82, 0.2 } }
    elseif boss and NpcDuels.Rewarded(npc.npc) then
        lines[#lines + 1] = { text = Text["Win once more for its trophy."], color = { 1, 0.82, 0.2 } }
    end
    if reason then lines[#lines + 1] = { text = NpcDuelButton.RefusalText(reason), color = { 1, 0.4, 0.3 } } end
    return lines
end

local function showTooltip(self)
    if not (GameTooltip and current) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(Format(Text["Companion duel with {name}"], { name = addon.Utility.Escape(current.name or "?") }), 1, 0.82, 0)
    for _, line in ipairs(NpcDuelButton.TooltipLines(current, addon.NpcDuels.Refusal(current, context()))) do
        local color = line.color or { 1, 1, 1 }
        GameTooltip:AddLine(line.text, color[1], color[2], color[3], true)
    end
    GameTooltip:Show()
end

local function build()
    button = CreateFrame("Button", nil, UIParent)
    button:SetSize(NpcDuelButton.SIZE, NpcDuelButton.SIZE)
    button:SetFrameStrata("DIALOG")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    addon.UIHelpers.SetTextureOr(button.icon, NpcDuelButton.ICON, { 0.8, 0.3, 0.2 })
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    button:SetScript("OnClick", function(self)
        if not current then return end
        local session, reason = addon.Duels.StartNpc(current)
        if not session then
            addon.Print(NpcDuelButton.RefusalText(reason))
            if self:IsMouseOver() then showTooltip(self) end
        end
    end)
    button:Hide()
end

-- Shows the button beside the dialog window shown now, for its NPC (hidden without an NPC or a window).
function NpcDuelButton.Update()
    local frame = shownFrame()
    local npc = frame and addon.Api.DialogNpc() or nil
    if not (frame and npc) then
        if button then button:Hide() end
        current = nil
        return
    end
    if not button then build() end
    local isNew = not current or current.npc ~= npc.npc or button:GetParent() ~= frame or not button:IsShown()
    current = npc
    local rect = NpcDuelButton.Layout(frame:GetWidth() or 0)
    button:SetParent(frame)
    button:SetFrameStrata("DIALOG")
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", frame, "TOPLEFT", rect.left, -rect.top)
    local reason = addon.NpcDuels.Refusal(npc, context())
    button.icon:SetDesaturated(reason ~= nil)
    button:SetAlpha(reason and 0.6 or 1)
    button:Show()
    if isNew then addon.NpcDuels.NoteFound(npc) end
end

-- the end of an NPC duel: record, reward once, one chat line
addon.Events.On("DUEL_CHANGED", function(session)
    if not (session and session.npc and session.phase == "ended") or session.npcFinished then return end
    session.npcFinished = true
    addon.Log.Protected("duel.npc.finish", "finishing an NPC duel failed", function()
        local npc = session.npc
        addon.NpcDuels.NoteTeams(npc, session.winner, session.teams, session.state and session.state.sides, addon.Utility.Now())
        local result = addon.NpcDuels.Finish(npc, session.winner, session.myUids and session.myUids.a or {},
            addon.Utility.Me(), addon.Utility.Now())
        local name = addon.Utility.Escape(npc.name or "?")
        if result.trophy then addon.Print(Format(Text["You won the trophy of {name}."], { name = name })) end
        if result.won and result.paid > 0 then
            addon.Print(Format(Text["You beat {name}: {coins} and {xp} XP for each companion of your team."],
                { name = name, coins = addon.Model.MoneyText(result.paid), xp = result.xp }))
        elseif result.won then
            addon.Print(Format(Text["You beat {name} again (the reward is given once)."], { name = name }))
        elseif result.counted then
            addon.Print(Format(Text["{name} won the duel."], { name = name }))
        end
    end)
end)

local events = CreateFrame("Frame")
for _, event in ipairs(SHOW_EVENTS) do pcall(events.RegisterEvent, events, event) end
for _, event in ipairs(CLOSE_EVENTS) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function()
    -- the game shows its window in the same event: look a frame later
    local function update() addon.Log.Protected("duel.npc.button", "the NPC duel button failed", NpcDuelButton.Update) end
    if C_Timer and C_Timer.After then C_Timer.After(0, update) else update() end
end)
