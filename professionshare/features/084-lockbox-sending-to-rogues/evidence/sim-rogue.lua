-- wow-ui-sim scenario: I am a rogue at the mailbox, Lockboxes tab. Three lockbox jobs sent to me (one half opened, one
-- fully opened with its return mail waiting, one past the timeout), one job I sent myself, lockboxes in my bags, and
-- the Details window of the half-opened job. The simulator has no real bags, tooltips or items, so those client calls
-- are stand-ins; everything else is the addon's own code.
local addon
for index = 1, 60 do
    local name, value = debug.getupvalue(SlashCmdList["PROFESSIONSHARE"], index)
    if not name then break end
    if name == "addon" then addon = value end
end
assert(addon, "no addon upvalue")
local me = addon.Utility.Me() or "Me-Realm"
local realm = me:match("%-(.+)$") or "Realm"
local sam, ann, vex = "Samwise-" .. realm, "Annabell-" .. realm, "Vexx-" .. realm
local DAY = 86400

------------------------------------------------------------------ items, icons, bags (the simulator knows no items)
local NAMES = { [4632] = "Ornate Bronze Lockbox", [4633] = "Heavy Bronze Lockbox", [4634] = "Iron Lockbox",
    [4636] = "Strong Iron Lockbox", [4637] = "Steel Lockbox", [4638] = "Reinforced Steel Lockbox",
    [858] = "Lesser Healing Potion", [929] = "Healing Potion", [2589] = "Linen Cloth", [2592] = "Wool Cloth",
    [1206] = "Moss Agate", [1210] = "Shadowgem", [3864] = "Citrine", [5498] = "Small Lustrous Pearl", [3928] = "Superior Healing Potion" }
local ICONS = { [4632] = "Interface\\Icons\\INV_Box_01", [4633] = "Interface\\Icons\\INV_Box_02", [4634] = "Interface\\Icons\\INV_Box_03",
    [4636] = "Interface\\Icons\\INV_Box_04", [4637] = "Interface\\Icons\\INV_Box_02", [4638] = "Interface\\Icons\\INV_Box_04",
    [858] = "Interface\\Icons\\INV_Potion_51", [929] = "Interface\\Icons\\INV_Potion_52", [2589] = "Interface\\Icons\\INV_Fabric_Linen_01" }
local itemName = addon.Api.ItemName
addon.Api.ItemName = function(itemID) return NAMES[itemID] or itemName(itemID) end
addon.Api.ItemIcon = function(itemID) return ICONS[itemID] or "Interface\\Icons\\INV_Misc_Gem_01" end
-- in my bags: two Iron Lockboxes of Samwise's job (one picked already), a Steel Lockbox of the timed-out job, and two
-- boxes of my own that no job waits for
local BAG = {
    { bag = 0, slot = 3, itemID = 4634, locked = false }, { bag = 0, slot = 4, itemID = 4634, locked = true },
    { bag = 1, slot = 1, itemID = 4637, locked = true },
    { bag = 1, slot = 2, itemID = 4632, locked = true }, { bag = 1, slot = 5, itemID = 4636, locked = true },
}
addon.Api.BagLockboxes = function() return BAG end
addon.Api.BagCount = function(itemID)
    local count = 0
    for _, box in ipairs(BAG) do if box.itemID == itemID then count = count + 1 end end
    return count
end
addon.Api.FreeBagSlots = function() return 9 end
addon.Api.PickLockName = function() return "Pick Lock" end
addon.Api.LockpickingSkill = function() return 185 end
local playerInformation = addon.Api.GetPlayerInformation
addon.Api.GetPlayerInformation = function()
    local information = playerInformation()
    information.class = "ROGUE"
    return information
end

------------------------------------------------------------------ guild: me as a rogue, two more rogues
addon.Store.PutCharacter({ name = vex, class = "ROGUE", level = 52, rev = 100, lp = 250, professions = {} })
addon.Store.PutCharacter({ name = "Shady-" .. realm, class = "ROGUE", level = 24, rev = 90, lp = 80, professions = {} })

------------------------------------------------------------------ lockbox jobs, with the clock moved back for each step
local board = addon.boxJobs
local rawNow = board.now
local base = math.floor(rawNow())
local offset = 0
board.now = function() return base + offset end
local function at(secondsAgo) offset = -secondsAgo end

-- Samwise sent 4 boxes two days ago; I took them, opened two
at(2 * DAY)
local half = board:Create(sam, me, { [4634] = 4 })
at(2 * DAY - 3600); board:AddEvent(half.id, "taken", me)
at(1 * DAY); board:RecordLoot(half.id, me, 4634, { [858] = 2, [2589] = 4 }, 1375)
at(1 * DAY - 120); board:RecordLoot(half.id, me, 4634, { [1206] = 1 }, 860)

-- Annabell's 3 boxes: all opened yesterday, the return mail is planned
at(3 * DAY)
local full = board:Create(ann, me, { [4633] = 2, [4632] = 1 })
at(3 * DAY - 600); board:AddEvent(full.id, "taken", me)
at(1 * DAY + 3000); board:RecordLoot(full.id, me, 4633, { [929] = 1, [2592] = 3 }, 2210)
at(1 * DAY + 2900); board:RecordLoot(full.id, me, 4633, { [1210] = 1 }, 1505)
at(1 * DAY + 2800); board:RecordLoot(full.id, me, 4632, nil, 640)

-- Vexx (another rogue) sent me a Steel Lockbox nine days ago, nothing happened since: past the 7-day timeout
at(9 * DAY)
local stale = board:Create(vex, me, { [4637] = 1 })
at(9 * DAY - 300); board:AddEvent(stale.id, "taken", me)

-- one I sent myself to Vexx: taken, one of two opened
at(DAY / 2)
local mine = board:Create(me, vex, { [4638] = 2 })
at(DAY / 2 - 900); board:AddEvent(mine.id, "taken", vex)
at(3600); board:RecordLoot(mine.id, vex, 4638, { [3864] = 1, [3928] = 1 }, 4120)
at(0)

------------------------------------------------------------------ open the mailbox, Lockboxes tab, Details window

do
    -- the simulator draws Blizzard's mail window without its art and text; the panel is anchored to a stand-in lying
    -- exactly over the real (shown) window, as in the 063 scene
    local realMailFrame = MailFrame
    if realMailFrame then realMailFrame:Show() end
    local standIn = CreateFrame("Frame", nil, UIParent)
    if realMailFrame then standIn:SetAllPoints(realMailFrame) else standIn:SetSize(340, 420); standIn:SetPoint("TOPLEFT", 20, -100) end
    MailFrame = standIn
    MailFrame:Show()
    addon.MailSender.OnMailShow()
end

addon.MailTabs.SetView("boxes")
addon.Events.Fire("DATA_CHANGED", "boxes")
if SIM_SUBTAB == "opening" then addon.LockboxPanel.ShowSubTab("opening") end
if SIM_SUBTAB ~= "nowindow" and SIM_SUBTAB ~= "opening" then addon.BoxWindow.Show(half.id) end
print("sim: lockbox jobs", #board:List(me, true))
