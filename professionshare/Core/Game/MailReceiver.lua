local addonName, addon = ...

-- Pickup tracking: notices when the player takes the items out of a tagged mail (MailQueue.Tag in the subject) and
-- records that on the order (MailQueue.ApplyPickup: history entry; the crafted item closes the order as done).
-- How: the inbox is read on every MAIL_INBOX_UPDATE (subject, sender, attachments, summed by tag and sender); the
-- functions that take items (TakeInboxItem, AutoLootMailItem, also used by "Open all" and other mail addons) mark the
-- mail's tag; what a marked tag lost between two readings was taken. A mail that is returned or expires is never
-- marked, so it does not count. Every client call is guarded: a missing or failing inbox API only turns this off.
-- Lockbox mails (BoxJobs): a tagged mail of a lockbox job writes `taken` (the rogue) or `done` (the sender's return
-- mail); lockboxes taken from an untagged mail become a job of mine (MailQueue.AdoptBoxPickup). At a rogue's mailbox the
-- tagged lockbox mails for me are taken into the bags by themselves, one item at a time, while a bag slot is free.
---@class MailReceiverModule
local MailReceiver = {}
addon.MailReceiver = MailReceiver

-- a mark counts this long after the take (a take that failed, e.g. full bags, must not count much later)
local TAKE_WINDOW_SECONDS = 15
local DEFAULT_ATTACHMENTS = 16

---@type table<string, InboxTotal>|nil the last reading (nil until the mailbox is open)
local lastTotals
---@type table<string, number> tag -> GetTime() of the take
local taking = {}

---@param name string
---@return any
local function global(name) return rawget(_G, name) end

---@return number
local function clock()
    local getTime = global("GetTime")
    return type(getTime) == "function" and getTime() or 0
end

---@param mailIndex integer
---@param attachIndex integer
---@return integer|nil itemID
---@return integer|nil count
local function attachment(mailIndex, attachIndex)
    local getItem = global("GetInboxItem")
    if type(getItem) ~= "function" then return nil, nil end
    local ok, _, itemID, _, count = pcall(getItem, mailIndex, attachIndex)
    if not ok or type(count) ~= "number" or count <= 0 then return nil, nil end
    if type(itemID) ~= "number" then
        local getLink = global("GetInboxItemLink")
        local okLink, link = false, nil
        if type(getLink) == "function" then okLink, link = pcall(getLink, mailIndex, attachIndex) end
        itemID = okLink and type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
    end
    if not itemID then return nil, nil end
    return itemID, count
end

---@param mailIndex integer
---@return InboxMail|nil
local function readMail(mailIndex)
    local getHeader = global("GetInboxHeaderInfo")
    if type(getHeader) ~= "function" then return nil end
    local ok, _, _, sender, subject, _, _, _, hasItem, _, wasReturned = pcall(getHeader, mailIndex)
    if not ok or type(subject) ~= "string" then return nil end
    local mail = { subject = subject, sender = type(sender) == "string" and sender or "", returned = wasReturned and true or false, items = {} }
    if hasItem then
        for attachIndex = 1, tonumber(global("ATTACHMENTS_MAX_RECEIVE")) or DEFAULT_ATTACHMENTS do
            local itemID, count = attachment(mailIndex, attachIndex)
            if itemID then mail.items[itemID] = (mail.items[itemID] or 0) + count end
        end
    end
    return mail
end

---@return InboxMail[]|nil nil when the inbox cannot be read
local function readInbox()
    local countMails = global("GetInboxNumItems")
    if type(countMails) ~= "function" then return nil end
    local ok, mailCount = pcall(countMails)
    if not ok or type(mailCount) ~= "number" then return nil end
    local mails = {}
    for mailIndex = 1, mailCount do mails[#mails + 1] = readMail(mailIndex) end
    return mails
end

---@param boxJob BoxJob
local function boxJobChanged(boxJob)
    if addon.Communication and addon.Communication.BroadcastBoxJob then addon.Communication.BroadcastBoxJob(boxJob) end
    if addon.Events then addon.Events.Fire("DATA_CHANGED", "boxes") end
end

-- A lockbox mail was taken out: its job, or a new job for lockboxes from an untagged mail. true when it was one.
---@param pickup MailPickup
---@return boolean handled
local function handleBoxPickup(pickup)
    local boxBoard, myName = addon.boxJobs, addon.Utility.Me()
    if not (boxBoard and myName) then return false end
    if pickup.tag:sub(1, #addon.MailQueue.UNTAGGED_BOX_PREFIX) == addon.MailQueue.UNTAGGED_BOX_PREFIX then
        local playerInformation = addon.Api.GetPlayerInformation()
        if playerInformation.class ~= "ROGUE" then return true end
        local adopted = addon.MailQueue.AdoptBoxPickup(boxBoard, pickup, myName)
        if adopted then
            addon.Log.Information("mail.pickup", "lockboxes from an untagged mail became a lockbox job", { job = adopted.id })
            boxJobChanged(adopted)
        end
        return true
    end
    local boxJob, changed = addon.MailQueue.ApplyBoxPickup(boxBoard, pickup, myName)
    if not boxJob then return false end
    addon.Log.Information("mail.pickup", "a lockbox mail was taken out", { job = boxJob.id, changed = changed })
    if changed then boxJobChanged(boxJob) end
    return true
end

---@param pickup MailPickup
local function handlePickup(pickup)
    if not addon.Privacy.Sharing(addon.db and addon.db.ui) then   -- only read: the order stays as the guild knows it
        addon.Log.Information("mail.pickup", "a tagged mail was taken out but not recorded: I only read", { tag = pickup.tag })
        return
    end
    if handleBoxPickup(pickup) then return end
    if not addon.orders then return end
    local order, closed = addon.MailQueue.ApplyPickup(addon.orders, pickup, addon.Utility.Me())
    if not order then
        addon.Log.Information("mail.pickup", "a tagged mail was taken out but is for no order of mine", { tag = pickup.tag })
        return
    end
    addon.Log.Information("mail.pickup", "a tagged mail was taken out and recorded on its order", { orderID = order.id, closed = closed })
    if addon.Communication and addon.Communication.BroadcastOrder then addon.Communication.BroadcastOrder(order) end
    if addon.Events then addon.Events.Fire("DATA_CHANGED", "orders") end
end

-- Reads the inbox; what a marked tag lost since the last reading was picked up.
function MailReceiver.Scan()
    if lastTotals == nil then return end   -- the mailbox is not open
    local mails = readInbox()
    if not mails then return end
    local now = clock()
    for tag, takenAt in pairs(taking) do
        if now - takenAt > TAKE_WINDOW_SECONDS then taking[tag] = nil end
    end
    local totals = addon.MailQueue.InboxTotals(mails)
    for key, total in pairs(addon.MailQueue.UntaggedBoxTotals(mails)) do totals[key] = total end
    for _, pickup in ipairs(addon.MailQueue.Pickups(lastTotals, totals, taking)) do
        taking[pickup.tag] = nil
        handlePickup(pickup)
    end
    lastTotals = totals
    MailReceiver.AutoTakeBoxes(mails)
end

------------------------------------------------------------------ auto-take of lockbox mails (the rogue)

local TAKE_STEP_SECONDS = 0.5
local autoTaking = false
---@type boolean the "bags full" message was shown during this visit
local toldBagsFull = false

-- The first attachment of a tagged lockbox mail for me (a job of mine as the rogue, not taken yet): mail and attachment
-- index, or nil.
---@param mails InboxMail[]
---@return integer|nil mailIndex
---@return integer|nil attachIndex
local function nextBoxAttachment(mails)
    local boxBoard, myName = addon.boxJobs, addon.Utility.Me()
    if not (boxBoard and myName) then return nil end
    for mailIndex, mail in ipairs(mails) do
        local tag = not mail.returned and addon.MailQueue.ParseTag(mail.subject)
        local boxJob, mode = nil, nil
        if tag then boxJob, mode = boxBoard:FindByTag(tag) end
        if boxJob and mode == "box" and boxJob.r == myName and next(mail.items) then
            for attachIndex = 1, tonumber(global("ATTACHMENTS_MAX_RECEIVE")) or DEFAULT_ATTACHMENTS do
                if attachment(mailIndex, attachIndex) then return mailIndex, attachIndex end
            end
        end
    end
    return nil
end

-- Takes the next lockbox of a tagged mail for me, then waits for the inbox to update before the next one. Stops with
-- one message when the bags are full; the mail keeps what was not taken (no `taken` event for it).
---@param mails InboxMail[]
function MailReceiver.AutoTakeBoxes(mails)
    if autoTaking or lastTotals == nil then return end
    if addon.db and addon.db.ui and addon.db.ui.boxAutoTake == false then return end
    local mailIndex, attachIndex = nextBoxAttachment(mails)
    if not mailIndex then return end
    if addon.Api.FreeBagSlots() < 1 then
        if not toldBagsFull then
            toldBagsFull = true
            addon.Print(addon.Text["Lockbox mail: your bags are full. Make room and open the mailbox again to take the rest."])
        end
        return
    end
    local takeItem = global("TakeInboxItem")
    if type(takeItem) ~= "function" then return end
    autoTaking = true
    local ok = pcall(takeItem, mailIndex, attachIndex)
    if not ok then addon.Log.Information("mail.autotake", "taking a lockbox from a mail failed", { mail = mailIndex }) end
    local after = global("C_Timer") and C_Timer.After
    -- the inbox update of this take may come while the step still waits: the next step reads the inbox itself
    if after then after(TAKE_STEP_SECONDS, function() autoTaking = false; MailReceiver.Scan() end) else autoTaking = false end
end

-- post-hook of the take functions: the mail at `mailIndex` is still listed at this point
---@param mailIndex any
function MailReceiver.OnTake(mailIndex)
    if lastTotals == nil or type(mailIndex) ~= "number" then return end
    local tag = addon.MailQueue.TakeKey(readMail(mailIndex))
    if not tag then return end
    taking[tag] = clock()
    local after = global("C_Timer") and C_Timer.After
    if after then after(1, MailReceiver.Scan) end   -- in case no inbox update follows
end

function MailReceiver.OnMailShow()
    taking, lastTotals, autoTaking, toldBagsFull = {}, {}, false, false
    MailReceiver.Scan()
end

function MailReceiver.OnMailClosed()
    MailReceiver.Scan()
    taking, lastTotals = {}, nil
end

-- the hooks on the take functions (called once from Core/Game/Events.lua)
function MailReceiver.Register()
    local hook = global("hooksecurefunc")
    if type(hook) ~= "function" then return end
    for _, functionName in ipairs({ "TakeInboxItem", "AutoLootMailItem" }) do
        if type(global(functionName)) == "function" then
            hook(functionName, function(mailIndex) MailReceiver.OnTake(mailIndex) end)
        end
    end
end
