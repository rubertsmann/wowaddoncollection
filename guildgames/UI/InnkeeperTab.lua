local addonName, addon = ...

-- The rest tab at an innkeeper's dialog: an icon on the right edge of the NPC dialog (GossipFrame), shown when the
-- dialog is an innkeeper's (Core/Minigames/Innkeeper.lua) and I have companions. A click opens the NPC dialogue window
-- with the innkeeper talking about my companions; "heal" makes everyone whole again (free), then the healing parade
-- plays. A dialog that opens straight into the vendor window fires no GOSSIP_SHOW and gets no tab.
---@class InnkeeperTabModule
local InnkeeperTab = {}
addon.InnkeeperTab = InnkeeperTab

local Text = addon.Text

InnkeeperTab.SIZE = 36
InnkeeperTab.TOP = 64           -- below the dialog's close button
InnkeeperTab.CLOSE_SIZE = 28    -- the dialog's close button sits in its top right corner, up to 2 px outside
InnkeeperTab.HEAL_SOUND = { "LEVELUP", "UI_EPICLOOT_TOAST" }

-- The tab's rectangle on a dialog of `frameWidth` x `frameHeight` (pixels from its top left, y down): outside the
-- right edge, touching it, below the close button. `close` is the space the close button may take.
---@param frameWidth number
---@param frameHeight number
---@return { tab: table, close: table, width: number, height: number }
function InnkeeperTab.Layout(frameWidth, frameHeight)
    local size = InnkeeperTab.SIZE
    return { width = frameWidth, height = frameHeight,
        tab = { left = frameWidth, right = frameWidth + size, top = InnkeeperTab.TOP, bottom = InnkeeperTab.TOP + size },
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

-- Heals every companion (free) and plays the parade; refused while a duel runs. True when it healed.
---@param npc table the innkeeper { npc, name, display }
---@return boolean
function InnkeeperTab.Heal(npc)
    if addon.Duels.Busy() then
        addon.Print(Text["Finish the duel first."])
        return false
    end
    local Wounds, AzeCaught = addon.Wounds, addon.AzeCaught
    local healed = Wounds.HealAll(AzeCaught.Roster())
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
    local summary = Wounds.Summary(addon.AzeCaught.Roster())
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
        self:SetLabel(InnkeeperTab.TooltipText(addon.Wounds.Summary(addon.AzeCaught.Roster())))
        if onEnter then onEnter(self) end
    end)
    widgets.tab = tab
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
        if event ~= "GOSSIP_SHOW" then InnkeeperTab.npc = nil end
        return false
    end
    InnkeeperTab.npc = addon.Api.NpcInfo("npc") or { name = rawget(_G, "UnitName") and UnitName("npc") or "?" }
    local tab = build(dialog)
    local rect = InnkeeperTab.Layout(dialog:GetWidth(), dialog:GetHeight()).tab
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", dialog, "TOPLEFT", rect.left, -rect.top)
    tab:Show()
    return true
end

local events = CreateFrame("Frame")
InnkeeperTab.events = events
pcall(events.RegisterEvent, events, "GOSSIP_SHOW")
pcall(events.RegisterEvent, events, "GOSSIP_CLOSED")
events:SetScript("OnEvent", function(_, event)
    addon.Log.Protected("innkeeper.tab", "the innkeeper tab failed", InnkeeperTab.Update, event)
end)
