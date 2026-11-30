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
    [14046] = "Runecloth Bag", [14047] = "Runecloth", [8343] = "Heavy Silken Thread", [7078] = "Essence of Fire" }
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
    [15] = { itemID = 4291, count = 2 } }
local cursor, attachments, outbox = nil, {}, {}
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(bagID) return bagID == 0 and 16 or 0 end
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
-- someone else's order nobody can mail for from these bags (an offer with "Show all"/"I can craft")
board:Create(guildie, 3873, 1, "white one please")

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

------------------------------------------------------------------ the compose window for the Runecloth Bags, with two
-- bag items shift-clicked in (Runecloth and Heavy Silken Thread)
addon.MailCompose.Open(runebag.id .. ":mats")
local realShift = IsShiftKeyDown
IsShiftKeyDown = function() return true end
for _, slot in ipairs({ 9, 10 }) do
    addon.MailCompose.OnModifiedItemClick("|Hitem:" .. BAG[slot].itemID .. "|h", { GetBagAndSlot = function() return 0, slot end })
end
IsShiftKeyDown = realShift

-- the compose window shown at start: the crafted-item mail for Guildie's shirts (Create mail on a row switches)
addon.MailCompose.Open(shirts.id .. ":item")
