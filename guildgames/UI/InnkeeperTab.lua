local addonName, addon = ...

-- The innkeeper tabs: two icons on the right edge of the NPC dialog (GossipFrame), shown when the dialog is an
-- innkeeper's (Core/Minigames/Innkeeper.lua) and I have companions. The rest tab opens the NPC dialogue window with the
-- innkeeper talking about my party; "heal" makes the party whole again and fills every need (free), then the healing
-- parade plays. The box tab below it opens the companion box (UI/CompanionBox.lua), which only opens here. A dialog
-- that opens straight into the vendor window fires no GOSSIP_SHOW and gets no tabs.
---@class InnkeeperTabModule
local InnkeeperTab = {}
addon.InnkeeperTab = InnkeeperTab

local Text = addon.Text

InnkeeperTab.SIZE = 36
InnkeeperTab.TOP = 64           -- below the dialog's close button
InnkeeperTab.GAP = 4            -- between the rest tab and the box tab
InnkeeperTab.CLOSE_SIZE = 28    -- the dialog's close button sits in its top right corner, up to 2 px outside
InnkeeperTab.HEAL_SOUND = { "LEVELUP", "UI_EPICLOOT_TOAST" }

-- The tab's rectangle on a dialog of `frameWidth` x `frameHeight` (pixels from its top left, y down): outside the
-- right edge, touching it, below the close button; the box tab under it. `close` is the space the close button may take.
---@param frameWidth number
---@param frameHeight number
---@return { tab: table, box: table, close: table, width: number, height: number }
function InnkeeperTab.Layout(frameWidth, frameHeight)
    local size, boxTop = InnkeeperTab.SIZE, InnkeeperTab.TOP + InnkeeperTab.SIZE + InnkeeperTab.GAP
    return { width = frameWidth, height = frameHeight,
        tab = { left = frameWidth, right = frameWidth + size, top = InnkeeperTab.TOP, bottom = InnkeeperTab.TOP + size },
        box = { left = frameWidth, right = frameWidth + size, top = boxTop, bottom = boxTop + size },
        close = { left = frameWidth - InnkeeperTab.CLOSE_SIZE, right = frameWidth + 2, top = -2, bottom = InnkeeperTab.CLOSE_SIZE } }
end

local widgets = {}
InnkeeperTab.widgets = widgets
---@type table|nil the innkeeper of the open dialog (Api.NpcInfo "npc")
InnkeeperTab.npc = nil

-- The tab's tooltip: what it does and how my companions are.
---@param summary { wounded: integer, fainted: integer }
---@return string
function InnkeeperTab.TooltipText(summary)
    local lines = { Text["Rest your companions"] }
    if summary.wounded > 0 then
        lines[#lines + 1] = Text["{wounded} wounded, {fainted} fainted"]:gsub("{wounded}", tostring(summary.wounded))
            :gsub("{fainted}", tostring(summary.fainted))
    else
        lines[#lines + 1] = Text["All companions are well."]
    end
    return table.concat(lines, "\n")
end

-- Rests the party (wounds healed, needs filled, free) and plays the parade; refused while a duel runs. True when it ran.
---@param npc table the innkeeper { npc, name, display }
---@return boolean
function InnkeeperTab.Heal(npc)
    if addon.Duels.Busy() then
        addon.Print(Text["Finish the duel first."])
        return false
    end
    local AzeCaught = addon.AzeCaught
    local healed = addon.Innkeeper.RestParty(AzeCaught.Party())
    addon.Events.Fire("CAUGHT_CHANGED")
    local name = addon.Utility.Escape(npc.name or "?")
    addon.Print((Text["{name}: your companions are rested ({count})."]:gsub("{name}", function() return name end)
        :gsub("{count}", tostring(#healed))))
    addon.Api.PlaySoundNamed(InnkeeperTab.HEAL_SOUND)
    AzeCaught.Journal("INFORMATION", "innkeeper", "companions healed at an innkeeper", { npc = npc.npc, healed = #healed })
    addon.NpcDialogueView.Parade(npc, addon.Innkeeper.Parade(healed))
    return true
end

-- Opens the innkeeper's conversation about my companions in the NPC dialogue window.
---@param npc table { npc, name, display }
function InnkeeperTab.Open(npc)
    local Wounds, Innkeeper = addon.Wounds, addon.Innkeeper
    local summary = Wounds.Summary(addon.AzeCaught.Party())
    local conversation = Innkeeper.Conversation(npc, summary, addon.Utility.Me(), Innkeeper.Seed(npc.npc, time and time() or 0))
    addon.NpcDialogueView.OpenConversation({ npc = npc, pages = conversation.pages, replies = conversation.replies,
        onReply = function(id)
            if id ~= "heal" then return false end
            return InnkeeperTab.Heal(npc)
        end })
    addon.Log.Information("innkeeper.dialogue", "the innkeeper dialogue opened", { npc = npc.npc, kind = conversation.kind })
end

local function build(dialog)
    if widgets.tab then return widgets.tab end
    local tab = addon.UI.Widgets.CreateIconButton(dialog, "rest", InnkeeperTab.SIZE, Text["Rest your companions"], function()
        addon.Log.Protected("innkeeper.open", "the innkeeper dialogue failed", function()
            InnkeeperTab.Open(InnkeeperTab.npc or { name = "?" })
        end)
    end)
    addon.UIHelpers.AddBorder(tab, { 0.3, 0.85, 0.3, 0.9 }, 0)
    local onEnter = tab:GetScript("OnEnter")
    tab:SetScript("OnEnter", function(self)
        self:SetLabel(InnkeeperTab.TooltipText(addon.Wounds.Summary(addon.AzeCaught.Party())))
        if onEnter then onEnter(self) end
    end)
    widgets.tab = tab
    local box = addon.UI.Widgets.CreateIconButton(dialog, "box", InnkeeperTab.SIZE, Text["Companion box"], function()
        addon.Log.Protected("innkeeper.box", "the companion box failed", function() addon.CompanionBox.Open() end)
    end)
    addon.UIHelpers.AddBorder(box, { 1, 0.82, 0.2, 0.9 }, 0)
    local onBoxEnter = box:GetScript("OnEnter")
    box:SetScript("OnEnter", function(self)
        self:SetLabel(addon.Locale.Format(Text["Companion box: {party} in the party, {box} in the box. Drag to swap."],
            { party = #addon.AzeCaught.Party(), box = #addon.AzeCaught.Boxed() }))
        if onBoxEnter then onBoxEnter(self) end
    end)
    widgets.box = box
    return tab
end

-- On a dialog opening or closing: shows the tab when it is an innkeeper's and I have companions, else hides it.
---@param event "GOSSIP_SHOW"|"GOSSIP_CLOSED"
---@return boolean shown
function InnkeeperTab.Update(event)
    local dialog = rawget(_G, "GossipFrame")
    local show = event == "GOSSIP_SHOW" and dialog ~= nil and #addon.AzeCaught.Roster() > 0
        and addon.Innkeeper.IsInnkeeper(addon.Api.GossipOptions())
    if not show then
        if widgets.tab then widgets.tab:Hide() end
        if widgets.box then widgets.box:Hide() end
        if event ~= "GOSSIP_SHOW" then InnkeeperTab.npc = nil end
        if event == "GOSSIP_CLOSED" and addon.CompanionBox then addon.CompanionBox.Close("gossip") end
        return false
    end
    InnkeeperTab.npc = addon.Api.NpcInfo("npc") or { name = rawget(_G, "UnitName") and UnitName("npc") or "?" }
    local tab = build(dialog)
    local layout = InnkeeperTab.Layout(dialog:GetWidth(), dialog:GetHeight())
    for _, pair in ipairs({ { tab, layout.tab }, { widgets.box, layout.box } }) do
        pair[1]:ClearAllPoints()
        pair[1]:SetPoint("TOPLEFT", dialog, "TOPLEFT", pair[2].left, -pair[2].top)
        pair[1]:Show()
    end
    return true
end

local events = CreateFrame("Frame")
InnkeeperTab.events = events
pcall(events.RegisterEvent, events, "GOSSIP_SHOW")
pcall(events.RegisterEvent, events, "GOSSIP_CLOSED")
events:SetScript("OnEvent", function(_, event)
    addon.Log.Protected("innkeeper.tab", "the innkeeper tab failed", InnkeeperTab.Update, event)
end)
