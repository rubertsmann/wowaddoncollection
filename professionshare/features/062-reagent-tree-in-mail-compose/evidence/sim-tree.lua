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
    [3486] = "Heavy Grinding Stone" }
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
    [19] = { itemID = 2772, count = 40 } }
local cursor, attachments, outbox = nil, {}, {}
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(bagID) return bagID == 0 and 20 or 0 end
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

------------------------------------------------------------------ the compose window for the helm: Steel Bar broken
-- down (Iron Bar + Coal), Iron Bar broken down again (Iron Ore), the Iron Ore line hovered
local jobID = helm.id .. ":mats"
addon.MailCompose.Open(jobID)
addon.MailCompose.ToggleTree("mats:3859")
addon.MailCompose.ToggleTree("mats:3859>3575")
local composeFrame = _G[addon.FRAME_PREFIX .. "MailComposeFrame"]
for _, line in ipairs(composeFrame and composeFrame.lines or {}) do
    if line:IsShown() and line.key == "mats:3859>3575>2772" then
        local onEnter = line:GetScript("OnEnter"); if onEnter then onEnter(line) end
    end
end
