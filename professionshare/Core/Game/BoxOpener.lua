local addonName, addon = ...

-- The rogue's side of a lockbox job: logs what each opened box held. A box use (the opening button, or the player's
-- own right-click on a lockbox, seen through the hooks on UseContainerItem) arms the opener; the loot window that opens
-- right after is read (items) and the money is measured from LOOT_OPENED to LOOT_CLOSED; when the window closes and the
-- bags hold one such box fewer (BoxJobs.IsBoxLoot), the loot goes to the job waiting longest for that box
-- (BoxJobs:MatchLoot) and the guild is told. A box no job waits for is not logged.
---@class BoxOpenerModule
local BoxOpener = {}
addon.BoxOpener = BoxOpener

---@type { itemID: integer, at: number, count: integer }|nil
local armed
---@type { itemID: integer, items: table<integer, integer>, money: integer, openedAt: number, fromWorld: boolean }|nil
local looting

---@return number
local function clock() return type(GetTime) == "function" and GetTime() or 0 end

-- A lockbox of `itemID` is being opened now.
---@param itemID integer|nil
function BoxOpener.Arm(itemID)
    if type(itemID) ~= "number" or not addon.Lockboxes.IsLockbox(itemID) then return end
    armed = { itemID = itemID, at = clock(), count = addon.Api.BagCount(itemID) }
end

-- post-hook of the container use functions: arms when the used slot holds a lockbox
---@param bagID any
---@param slot any
function BoxOpener.OnUseContainerItem(bagID, slot)
    if type(bagID) ~= "number" or type(slot) ~= "number" then return end
    local stack = addon.MailSender and addon.MailSender.StackAt(bagID, slot)
    if stack then BoxOpener.Arm(stack.itemID) end
end

function BoxOpener.OnLootOpened()
    if not armed then return end
    local contents = addon.Api.LootContents()
    looting = { itemID = armed.itemID, items = contents.items, money = addon.Api.Money(), openedAt = clock(),
        fromWorld = contents.fromWorld }
end

function BoxOpener.OnLootClosed()
    local opened, use = looting, armed
    looting, armed = nil, nil
    if not (opened and use) then return end
    local BoxJobs, myName, boxBoard = addon.BoxJobs, addon.Utility.Me(), addon.boxJobs
    if not (boxBoard and myName) then return end
    if not BoxJobs.IsBoxLoot(use, opened.openedAt, opened.fromWorld, addon.Api.BagCount(use.itemID)) then return end
    if not addon.Privacy.Sharing(addon.db and addon.db.ui) then
        addon.Log.Information("box.loot", "an opened lockbox was not logged: I only read", { item = use.itemID })
        return
    end
    local job = boxBoard:MatchLoot(myName, use.itemID)
    if not job then
        addon.Log.Information("box.loot", "an opened lockbox belongs to no lockbox job", { item = use.itemID })
        return
    end
    local copper = math.max(0, addon.Api.Money() - opened.money)
    local entry = boxBoard:RecordLoot(job.id, myName, use.itemID, opened.items, copper)
    if not entry then return end
    addon.Log.Information("box.loot", "an opened lockbox was logged on its job", { job = job.id, item = use.itemID, copper = copper })
    if addon.Communication.BroadcastBoxJob then addon.Communication.BroadcastBoxJob(job) end
    if addon.Events then addon.Events.Fire("DATA_CHANGED", "boxes") end
end

-- the events and hooks (called once from Core/Game/Events.lua)
---@param register fun(eventName: string, handler: function)
function BoxOpener.Register(register)
    register("LOOT_OPENED", BoxOpener.OnLootOpened)
    register("LOOT_CLOSED", BoxOpener.OnLootClosed)
    if type(hooksecurefunc) ~= "function" then return end
    if C_Container and type(C_Container.UseContainerItem) == "function" then
        hooksecurefunc(C_Container, "UseContainerItem", function(bagID, slot) BoxOpener.OnUseContainerItem(bagID, slot) end)
    end
    if type(rawget(_G, "UseContainerItem")) == "function" then
        hooksecurefunc("UseContainerItem", function(bagID, slot) BoxOpener.OnUseContainerItem(bagID, slot) end)
    end
end
