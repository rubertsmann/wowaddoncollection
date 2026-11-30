-- a stand-in Auctionator with sample prices (copper per item); Dense Grinding Stone has none
local SIM_PRICES = { [12359] = 8000, [10620] = 7000, [12360] = 400000, [12662] = 15000, [12808] = 20000, [12361] = 30000,
    [12365] = 2500, [8170] = 12000, [4304] = 3000, [4234] = 1200, [2319] = 600, [2318] = 200, [2934] = 5, [12363] = 300000,
    [12782] = 1200000, [3859] = 2500, [3575] = 1500, [3857] = 500, [2772] = 400 }
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, itemID) return SIM_PRICES[itemID] end } } }

-- wow-ui-sim scenario: an open order of mine that a crafter claimed, the reagents in my bags, the mailbox open.
-- The simulator has no real bags, cursor, attachments or mail server, so those client calls are stand-ins here (like
-- tests/test_mail_sender.lua); everything else is the addon's own code: planning, filling, Send, closing the row.
local addon
for index = 1, 60 do
    local name, value = debug.getupvalue(SlashCmdList["PROFESSIONSHARE"], index)
    if not name then break end
    if name == "addon" then addon = value end
end
assert(addon, "no addon upvalue")
local me = addon.Utility.Me() or "Me-Realm"
local realm = me:match("%-(.+)$") or "Realm"
local crafter, guildie = "Threadwise-" .. realm, "Guildie-" .. realm

------------------------------------------------------------------ item names (the simulator knows no items)
local NAMES = { [4338] = "Mageweave Cloth", [4339] = "Bolt of Mageweave", [4306] = "Silk Cloth", [4305] = "Bolt of Silk Cloth",
    [2589] = "Linen Cloth", [4291] = "Silken Thread", [10034] = "Black Swashbuckler's Shirt",
    [14048] = "Bolt of Runecloth", [8170] = "Rugged Leather", [14341] = "Rune Thread", [14227] = "Ironweb Spider Silk",
    [14046] = "Runecloth Bag", [14047] = "Runecloth", [8343] = "Heavy Silken Thread", [7078] = "Essence of Fire",
    [7922] = "Steel Plate Helm", [3859] = "Steel Bar", [3575] = "Iron Bar", [3857] = "Coal", [2772] = "Iron Ore",
    [3486] = "Heavy Grinding Stone",
    [12782] = "Corruption", [12359] = "Thorium Bar", [12360] = "Arcanite Bar", [12662] = "Demonic Rune",
    [12808] = "Essence of Undeath", [12361] = "Blue Sapphire", [12644] = "Dense Grinding Stone", [12363] = "Arcane Crystal",
    [12365] = "Dense Stone", [10620] = "Thorium Ore", [8170] = "Rugged Leather", [4304] = "Thick Leather",
    [4234] = "Heavy Leather", [2319] = "Medium Leather", [2318] = "Light Leather", [2934] = "Ruined Leather Scraps" }
local itemName = addon.Api.ItemName
addon.Api.ItemName = function(itemID) return NAMES[itemID] or itemName(itemID) end

------------------------------------------------------------------ bags, cursor and the Send Mail attachments
-- bag 0: 20 + 5 Mageweave Cloth (exactly the 25 the order needs: whole stacks), 4 Silk Cloth, 12 Linen Cloth
local BAG = { [1] = { itemID = 4338, count = 20 }, [2] = { itemID = 4338, count = 5 }, [3] = { itemID = 4306, count = 4 },
    [4] = { itemID = 2589, count = 12 },
    -- for the Runecloth Bag order: bolts and leather (more than needed), no rune thread or spider silk, one finished bag
    [5] = { itemID = 14048, count = 7 }, [6] = { itemID = 14048, count = 3 }, [7] = { itemID = 8170, count = 6 },
    [8] = { itemID = 14046, count = 1 }, [9] = { itemID = 14047, count = 20 }, [10] = { itemID = 8343, count = 5 },
    [11] = { itemID = 7078, count = 2 },
    -- for the shirt order I claimed: three crafted shirts (they do not stack) and 2 Silken Thread
    [12] = { itemID = 10034, count = 1 }, [13] = { itemID = 10034, count = 1 }, [14] = { itemID = 10034, count = 1 },
    [15] = { itemID = 4291, count = 2 },
    -- for the Steel Plate Helm: 4 of 10 Steel Bars, 2 Iron Bars, Coal and Iron Ore to break the rest down into
    [16] = { itemID = 3859, count = 4 }, [17] = { itemID = 3575, count = 2 }, [18] = { itemID = 3857, count = 10 },
    [19] = { itemID = 2772, count = 40 },
    -- for Corruption: half the Thorium Bars, ore for the rest, runes, essences, one sapphire, stone, some leather
    [20] = { itemID = 12359, count = 20 }, [21] = { itemID = 10620, count = 30 }, [22] = { itemID = 12363, count = 1 },
    [23] = { itemID = 12662, count = 16 }, [24] = { itemID = 12808, count = 8 }, [25] = { itemID = 12361, count = 1 },
    [26] = { itemID = 12365, count = 8 }, [27] = { itemID = 4304, count = 10 }, [28] = { itemID = 2934, count = 200 } }
local cursor, attachments, outbox = nil, {}, {}
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(bagID) return bagID == 0 and 28 or 0 end
C_Container.GetContainerItemInfo = function(bagID, slot)
    local entry = bagID == 0 and BAG[slot]
    if not entry then return nil end
    return { itemID = entry.itemID, stackCount = entry.count, isLocked = false, isBound = false }
end
C_Container.PickupContainerItem = function(bagID, slot)
    if bagID ~= 0 then return end
    local entry = BAG[slot]
    if cursor then
        if entry then return end
        BAG[slot] = { itemID = cursor.itemID, count = cursor.count }
        if cursor.source then cursor.source.count = cursor.source.count - cursor.count end
        cursor = nil
        return
    end
    if entry then cursor = { itemID = entry.itemID, count = entry.count, fromSlot = slot } end
end
C_Container.SplitContainerItem = function(bagID, slot, count)
    local entry = bagID == 0 and BAG[slot]
    if entry then cursor = { itemID = entry.itemID, count = count, source = entry } end
end
CursorHasItem = function() return cursor ~= nil end
GetCursorInfo = function() return cursor and "item" or nil end
ClearCursor = function() cursor = nil end
ATTACHMENTS_MAX_SEND = 12
ClickSendMailItemButton = function(index, clear)
    if clear then
        local attachment = attachments[index]
        if attachment then BAG[attachment.fromSlot or 15] = { itemID = attachment.itemID, count = attachment.count } end
        attachments[index] = nil
        return
    end
    if not cursor or attachments[index] then return end
    attachments[index] = cursor
    if cursor.fromSlot then BAG[cursor.fromSlot] = nil end
    cursor = nil
end
HasSendMailItem = function(index) return attachments[index] ~= nil end
GetSendMailItem = function(index)
    local attachment = attachments[index]
    if not attachment then return nil end
    return NAMES[attachment.itemID] or ("Item " .. attachment.itemID), attachment.itemID, nil, attachment.count, 1
end
-- the mail server: takes the mail with its attachments and confirms (the addon's SendMail hook and MAIL_SEND_SUCCESS)
SendMail = function(recipient, subject, body)
    addon.MailSender.OnSendMail(recipient)
    outbox[#outbox + 1] = { recipient = recipient, subject = subject, items = attachments }
    attachments = {}
    addon.MailSender.OnSendSuccess()
end
SIM_OUTBOX = outbox

------------------------------------------------------------------ orders
local board = addon.orders
-- the simulator's server time has a fraction; the game's is whole
local rawNow = board.now
board.now = function() return math.floor(rawNow()) end
addon.Store.PutCatalog({
    [3865] = { name = "Bolt of Mageweave", produces = 4339, reagents = { { itemID = 4338, count = 5 } } },
    [2964] = { name = "Bolt of Silk Cloth", produces = 4305, reagents = { { itemID = 4306, count = 4 } } },
    [18405] = { name = "Runecloth Bag", produces = 14046, reagents = { { itemID = 14048, count = 5 }, { itemID = 8170, count = 2 },
        { itemID = 14341, count = 1 }, { itemID = 14227, count = 2 } } },
    [9935] = { name = "Steel Plate Helm", produces = 7922, reagents = { { itemID = 3859, count = 10 }, { itemID = 3486, count = 1 } } },
    [3569] = { name = "Smelt Steel", produces = 3859, reagents = { { itemID = 3575, count = 1 }, { itemID = 3857, count = 1 } } },
    [3307] = { name = "Smelt Iron", produces = 3575, reagents = { { itemID = 2772, count = 1 } } },
    [18401] = { name = "Bolt of Runecloth", produces = 14048, reagents = { { itemID = 14047, count = 5 } } },
    [3873] = { name = "Black Swashbuckler's Shirt", produces = 10034, reagents = { { itemID = 4339, count = 1 }, { itemID = 4291, count = 1 } } },
})
-- my open request: 5 Bolts of Mageweave, claimed by a crafter -> "Send mats": 25 Mageweave Cloth, all in the bags
local mageweave = board:Create(me, 3865, 5, "for the bags")
board:Claim(mageweave.id, crafter)
-- my open request: 2 Bolts of Silk Cloth -> 8 Silk Cloth, only 4 in the bags (partly sent, the rest stays open)
local silk = board:Create(me, 2964, 2, "")
board:Claim(silk.id, crafter)
-- my open request: 2 Runecloth Bags -> 10 bolts, 4 leather (in the bags), 2 rune thread, 4 spider silk (missing)
local runebag = board:Create(me, 18405, 2, "two please")
board:Claim(runebag.id, crafter)
-- Guildie's order for 3 Black Swashbuckler's Shirts that I claimed -> "Send crafted": the 3 shirts in the bags
local shirts = board:Create(guildie, 3873, 3, "black please")
board:Claim(shirts.id, me)
-- my open request: a Steel Plate Helm -> 10 Steel Bars (4 in the bags) + a Heavy Grinding Stone (none)
local helm = board:Create(me, 9935, 1, "for my alt")
board:Claim(helm.id, crafter)
-- someone else's order nobody can mail for from these bags (an offer with "Show all"/"I can craft")
board:Create(guildie, 3873, 1, "white one please")

-- Corruption and its reagent recipes, as saved in the live catalog
SIM_CATALOG = {
    [2881] = { name = "Leichtes Leder", produces = 2318, reagents = { { itemID = 2934, count = 3 } } },
    [16153] = { name = "Smelt Thorium", produces = 12359, reagents = { { itemID = 10620, count = 1 } } },
    [16639] = { name = "Dense Grinding Stone", produces = 12644, reagents = { { itemID = 12365, count = 4 } } },
    [16985] = { name = "Corruption", produces = 12782, reagents = { { itemID = 12359, count = 40 }, { itemID = 12360, count = 2 }, { itemID = 12662, count = 16 }, { itemID = 12808, count = 8 }, { itemID = 12361, count = 2 }, { itemID = 12644, count = 2 }, { itemID = 8170, count = 4 } } },
    [17187] = { name = "Transmute: Arcanite", produces = 12360, reagents = { { itemID = 12359, count = 1 }, { itemID = 12363, count = 1 } } },
    [20648] = { name = "Medium Leather", produces = 2319, reagents = { { itemID = 2318, count = 4 } } },
    [20649] = { name = "Heavy Leather", produces = 4234, reagents = { { itemID = 2319, count = 5 } } },
    [20650] = { name = "Thick Leather", produces = 4304, reagents = { { itemID = 4234, count = 6 } } },
    [22331] = { name = "Rugged Leather", produces = 8170, reagents = { { itemID = 4304, count = 6 } } },
}
-- items: 2318, 2319, 2934, 4234, 4304, 8170, 10620, 12359, 12360, 12361, 12363, 12365, 12644, 12662, 12782, 12808

addon.Store.PutCatalog(SIM_CATALOG)
local corruption = board:Create(me, 16985, 1, "the biggest one")
board:Claim(corruption.id, crafter)

------------------------------------------------------------------ open the window and the mailbox
addon.UI.Show()
addon.UI.SelectTab("orders")
do
    -- the simulator draws Blizzard's mail window without its art and text, and frames parented to it lose their text
    -- too; the panel is anchored to a stand-in lying exactly over the real (shown) window
    local realMailFrame = MailFrame
    if realMailFrame then realMailFrame:Show() end
    local standIn = CreateFrame("Frame", nil, UIParent)
    if realMailFrame then standIn:SetAllPoints(realMailFrame) else standIn:SetSize(340, 420); standIn:SetPoint("TOPLEFT", 20, -100) end
    if realMailFrame then
        -- the tab code reads these from MailFrame
        for _, field in ipairs({ "numTabs", "selectedTab", "Tabs" }) do standIn[field] = realMailFrame[field] end
    end
    MailFrame = standIn
    MailFrame:Show()
    addon.MailSender.OnMailShow()
end
addon.Events.Fire("DATA_CHANGED", "mail")
addon.MailPanel.Refresh()

------------------------------------------------------------------ the compose window for Corruption, every level
-- broken down, the deepest line (Ruined Leather Scraps) hovered
local jobID = corruption.id .. ":mats"
addon.MailCompose.Open(jobID)
local state = addon.MailCompose.state
for _ = 1, 20 do
    local opened = false
    for _, entry in ipairs(state.entries) do
        if entry.expandable and not entry.expanded then addon.MailCompose.ToggleTree(entry.key); opened = true; break end
    end
    if not opened then break end
end
local composeFrame = _G[addon.FRAME_PREFIX .. "MailComposeFrame"]
for _, line in ipairs(composeFrame and composeFrame.lines.send or {}) do
    if line:IsShown() and line.itemID == 2934 then
        local onEnter = line:GetScript("OnEnter"); if onEnter then onEnter(line) end
    end
end

for i = 1, 6 do addon.orders:Create(guildie, 3873, i, "") end
addon.db.ui.mailPanelFilter = { mine = true, claimed = true, can = true, all = true, sent = true }
addon.Events.Fire("DATA_CHANGED", "mail")
