local addonName, addon = ...

-- Mail queue: mails prepared from crafting orders, waiting for the next open mailbox. A job is either the order's
-- reagents for a crafter ("mats") or the crafted item for the requester ("item"); it keeps its own copy of recipient,
-- label and remaining amounts, so it outlives the order. Saved per character (db.mailQueue[characterName] = jobs).
-- Jobs are planned from the orders by MailQueue:Sync (my requests with a claimer: mats; my claims: the item). A job
-- that is done stays in the list, closed, until its order closes, so the mailbox panel shows what was already sent;
-- a removed job stays hidden, so planning does not bring it back.
-- Pure: Core/Game/MailSender.lua reads the bags and the mailbox and executes the plan made here.

---@alias MailMode "mats"|"item"|"box"|"boxret" box: lockboxes to a rogue, boxret: the rogue's return mail (BoxJobs)
---@alias MailJobClosed "sent"|"finished"|"confirmed"|"removed"

---@class MailJob
---@field id string orderID .. ":" .. mode
---@field orderID string
---@field mode MailMode
---@field recipient string canonical "Name-Realm"
---@field recipeID integer
---@field qty integer order quantity
---@field label string recipe name snapshot (raw, escape before display)
---@field items table<integer, integer> itemID -> amount still to send
---@field createdAt integer
---@field closed? MailJobClosed
---@field partial? boolean something of it was sent already
---@field auto? boolean planned by MailQueue:Sync (not added by hand)

---@class BagStack
---@field bag integer
---@field slot integer
---@field itemID integer
---@field count integer
---@field locked? boolean
---@field bound? boolean

---@class MailAction
---@field kind "whole"|"split" whole: pick up the stack; split: split `count` into a free bag slot, attach that
---@field bag integer
---@field slot integer
---@field itemID integer
---@field count integer

---@class MailPlan
---@field actions MailAction[]
---@field attached table<integer, integer> what the actions attach, by item
---@field missing table<integer, integer> not in the bags (or only bound / locked / no free bag slot for the split)
---@field deferred table<integer, integer> in the bags but past the attachment limit: the next mail
---@field bound table<integer, boolean> items seen only as soulbound stacks
---@field noFreeSlot boolean a split was needed but no bag slot was free

---@class MailQueue
---@field jobs MailJob[]
local MailQueue = {}
MailQueue.__index = MailQueue
addon.MailQueue = MailQueue

MailQueue.ATTACHMENT_LIMIT = 12
local MAXIMUM_JOBS, MAXIMUM_ITEMS_PER_JOB, MAXIMUM_AMOUNT = 100, 40, 100000
---@type table<string, boolean>
local CLOSE_KINDS = { sent = true, finished = true, confirmed = true, removed = true }

---@param backingTable table db.mailQueue
---@param characterName string
---@param now fun(): integer
---@return MailQueue
function MailQueue.New(backingTable, characterName, now)
    if type(backingTable[characterName]) ~= "table" then backingTable[characterName] = {} end
    return setmetatable({ jobs = backingTable[characterName], now = now }, MailQueue)
end

---@param playerName any
---@return string|nil
local function canonical(playerName)
    if type(playerName) ~= "string" or not addon.Utility.IsSafeName(playerName) then return nil end
    return addon.Utility.CanonicalName(playerName) or playerName
end

-- The job for an order in `mode`, sent to `recipient`; nil and a reason ("noRecipient", "self", "noData") when there
-- is nothing to queue.
---@param store table
---@param order Order
---@param mode MailMode
---@param recipient string|nil
---@param myName string
---@return MailJob|nil
---@return string|nil reason
function MailQueue.JobForOrder(store, order, mode, recipient, myName)
    local recipientName = canonical(recipient)
    if not recipientName then return nil, "noRecipient" end
    if recipientName == (canonical(myName) or myName) then return nil, "self" end
    local catalogEntry = store.GetRecipe(order.recipeID)
    local items = {}
    if mode == "mats" then
        for _, reagent in ipairs(catalogEntry and catalogEntry.reagents or {}) do
            items[reagent.itemID] = (items[reagent.itemID] or 0) + reagent.count * order.qty
        end
    elseif mode == "item" then
        if catalogEntry and catalogEntry.produces then items[catalogEntry.produces] = order.qty end
    else
        return nil, "noData"
    end
    if next(items) == nil then return nil, "noData" end
    return { id = order.id .. ":" .. mode, orderID = order.id, mode = mode, recipient = recipientName,
        recipeID = order.recipeID, qty = order.qty, label = (catalogEntry and catalogEntry.name) or order.name or ("#" .. order.recipeID),
        items = items, createdAt = order.createdAt }
end

------------------------------------------------------------------ planning from the orders

-- The crafter who confirmed that the order's reagents are complete (a reagent pickup without items, written by
-- "Mats complete" in the order window), or nil.
---@param order Order
---@return string|nil
function MailQueue.MatsConfirmedBy(order)
    for _, pickup in ipairs(order.rcv or {}) do
        if pickup.m == "mats" and pickup.i == nil then
            local claim = order.claims and order.claims[pickup.b]
            if claim then return pickup.b end
        end
    end
end

---@param order Order
---@param mode MailMode
---@param sender string
---@return boolean
local function mailedComplete(order, mode, sender)
    for _, mail in ipairs(order.ml or {}) do
        if mail.m == mode and mail.b == sender and mail.c then return true end
    end
    return false
end

---@param orderBoard OrderBoard
---@param order Order
---@return boolean
local function isLive(orderBoard, order)
    local status = orderBoard:Status(order)
    return status == "open" or status == "claimed" or status == "mailed"
end

-- the claimers of `order` other than me, sorted
---@param orderBoard OrderBoard
---@param order Order
---@param myName string
---@return string[]
function MailQueue.OtherClaimers(orderBoard, order, myName)
    local others = {}
    for _, crafter in ipairs(orderBoard:Claimers(order)) do
        if crafter ~= myName then others[#others + 1] = crafter end
    end
    return others
end

-- Should I mail something for `order` without being asked? "mats" for my request that someone else claimed, "item"
-- for an order I claimed (nil: nothing to plan). A mail already sent complete, or confirmed reagents, plan nothing.
---@param store table
---@param orderBoard OrderBoard
---@param order Order
---@param myName string
---@return MailMode|nil mode
---@return string|nil recipient
function MailQueue.PlannedMail(store, orderBoard, order, myName)
    if not isLive(orderBoard, order) then return nil end
    local catalogEntry = store.GetRecipe(order.recipeID)
    if not catalogEntry then return nil end
    if order.requester == myName then
        local others = MailQueue.OtherClaimers(orderBoard, order, myName)
        if #others == 0 or #(catalogEntry.reagents or {}) == 0 then return nil end
        if mailedComplete(order, "mats", myName) or MailQueue.MatsConfirmedBy(order) then return nil end
        return "mats", others[1]
    end
    local myClaim = order.claims[myName]
    if myClaim and myClaim.state == "claimed" and catalogEntry.produces and orderBoard:Status(order) ~= "mailed"
        and not mailedComplete(order, "item", myName) then
        return "item", order.requester
    end
    return nil
end

-- Brings the queue up to date with the orders: adds a job for every planned mail that has none, closes a reagent job
-- once a crafter confirmed the reagents, drops jobs whose order was cancelled (or done, except an item still to mail),
-- drops closed jobs whose order is gone, and drops an untouched planned reagent job whose crafter withdrew (planned again for
-- the next crafter). Returns true when anything changed.
---@param store table
---@param orderBoard OrderBoard
---@param myName string
---@return boolean changed
function MailQueue:Sync(store, orderBoard, myName)
    if not (orderBoard and myName) then return false end
    local changed = false
    for index = #self.jobs, 1, -1 do
        local job = self.jobs[index]
        local order = orderBoard:Get(job.orderID)
        local drop = false
        if not order then
            drop = job.closed ~= nil
        elseif order.closed == "cancelled" then
            drop = true
        elseif order.closed == "done" then
            drop = job.closed ~= nil or job.mode == "mats"
        elseif not job.closed and job.mode == "mats" then
            if MailQueue.MatsConfirmedBy(order) then
                job.closed, changed = "confirmed", true
            elseif job.auto and not job.partial then
                local claim = order.claims[job.recipient]
                drop = not (claim and claim.state == "claimed")
            end
        end
        if drop then table.remove(self.jobs, index); changed = true end
    end
    for _, order in ipairs(orderBoard:List()) do
        local mode, recipient = MailQueue.PlannedMail(store, orderBoard, order, myName)
        if mode and not self:Get(order.id .. ":" .. mode) then
            local job = MailQueue.JobForOrder(store, order, mode, recipient, myName)
            if job then job.auto = true end
            if job and self:Add(job) then changed = true end
        end
    end
    return changed
end

-- Orders the panel offers on top of the planned jobs, as jobs that are not in the queue yet: live orders of others I
-- could mail the crafted item for. Only those whose recipe I know, unless `showAll`.
---@param store table
---@param orderBoard OrderBoard
---@param myName string
---@param showAll boolean
---@return MailJob[]
function MailQueue:Candidates(store, orderBoard, myName, showAll)
    local candidates = {}
    if not (orderBoard and myName) then return candidates end
    local myRecord = store.GetCharacter and store.GetCharacter(myName)
    for _, order in ipairs(orderBoard:List()) do
        if order.requester ~= myName and isLive(orderBoard, order) and orderBoard:Status(order) ~= "mailed"
            and not self:Get(order.id .. ":item") then
            local knows = store.Knows and store.Knows(myRecord, order.recipeID)
            if showAll or knows then
                local job = MailQueue.JobForOrder(store, order, "item", order.requester, myName)
                if job then candidates[#candidates + 1] = job end
            end
        end
    end
    return candidates
end

-- Switches an untouched reagent job to another crafter of the order (several claimers); false when it cannot.
---@param jobID string
---@param recipient string
---@return boolean
function MailQueue:SetRecipient(jobID, recipient)
    local job = self:Get(jobID)
    local recipientName = canonical(recipient)
    if not job or job.closed or job.partial or not recipientName then return false end
    job.recipient = recipientName
    return true
end

-- every job the player sees: open ones and closed ones that are not removed
---@return MailJob[]
function MailQueue:List()
    local visible = {}
    for _, job in ipairs(self.jobs) do
        if job.closed ~= "removed" then visible[#visible + 1] = job end
    end
    return visible
end

-- the jobs that still wait for a mail
---@return MailJob[]
function MailQueue:Open()
    local open = {}
    for _, job in ipairs(self.jobs) do
        if not job.closed then open[#open + 1] = job end
    end
    return open
end

---@return MailJob|nil
function MailQueue:First() return self:Open()[1] end

---@param jobID string
---@return MailJob|nil
---@return integer|nil index
function MailQueue:Get(jobID)
    for index, job in ipairs(self.jobs) do
        if job.id == jobID then return job, index end
    end
end

---@param job MailJob
---@return boolean added
---@return string|nil reason "duplicate"|"full"
function MailQueue:Add(job)
    if self:Get(job.id) then return false, "duplicate" end
    if #self.jobs >= MAXIMUM_JOBS then return false, "full" end
    self.jobs[#self.jobs + 1] = job
    return true
end

---@param jobID string
---@return boolean removed
function MailQueue:Remove(jobID)
    local _, index = self:Get(jobID)
    if not index then return false end
    table.remove(self.jobs, index)
    return true
end

-- Closes a job without deleting it: "finished" (done by hand), "removed" (hidden; planning does not add it again),
-- "confirmed" (the crafter has all mats), "sent" (nothing left to send).
---@param jobID string
---@param closeKind MailJobClosed
---@return boolean closed
function MailQueue:Close(jobID, closeKind)
    local job = self:Get(jobID)
    if not job or (job.closed and closeKind ~= "removed") then return false end
    job.closed = closeKind
    return true
end

---@param jobID string
function MailQueue:MoveUp(jobID)
    local _, index = self:Get(jobID)
    if index and index > 1 then self.jobs[index], self.jobs[index - 1] = self.jobs[index - 1], self.jobs[index] end
end

-- What of `sentCounts` (attached items by id) counts for the job: only its items, at most what it still needs.
---@param job MailJob
---@param sentCounts table<integer, integer>
---@return table<integer, integer>
function MailQueue.Delivered(job, sentCounts)
    local delivered = {}
    for itemID, count in pairs(sentCounts or {}) do
        local remaining = job.items[itemID]
        if remaining and type(count) == "number" and count > 0 then delivered[itemID] = math.min(count, remaining) end
    end
    return delivered
end

-- The order's mail entry (Orders:RecordMail) for a mail of `job` sent by `sender`: what it carried (flat
-- { itemID, count, ... } sorted by item id, at most Orders.MAXIMUM_MAIL_ITEMS pairs), whether the job is complete with
-- it, and whether the player marked it by hand.
---@param job MailJob
---@param sender string
---@param delivered table<integer, integer>
---@param complete boolean
---@param byHand boolean
---@return table
function MailQueue.MailEntry(job, sender, delivered, complete, byHand)
    return { m = job.mode, b = sender, r = job.recipient, c = complete or nil, h = byHand or nil,
        i = MailQueue.FlatItems(delivered) }
end

-- { itemID, count, ... } sorted by item id, at most Orders.MAXIMUM_MAIL_ITEMS pairs; nil when the map is empty
---@param itemMap table<integer, integer>|nil
---@return integer[]|nil
function MailQueue.FlatItems(itemMap)
    local itemIDs = {}
    for itemID in pairs(itemMap or {}) do itemIDs[#itemIDs + 1] = itemID end
    table.sort(itemIDs)
    local items = {}
    for index = 1, math.min(#itemIDs, addon.Orders.MAXIMUM_MAIL_ITEMS) do
        items[#items + 1] = itemIDs[index]
        items[#items + 1] = itemMap[itemIDs[index]]
    end
    return #items > 0 and items or nil
end

------------------------------------------------------------------ lockbox mails (BoxJobs)
-- A lockbox mail is a queue job like an order mail: `orderID` holds the lockbox job's id, `recipeID` the first item's
-- id, `qty` the number of boxes (or items). The lockbox job itself is created only once the mail went out.

---@param items table<integer, integer>
---@return integer firstItemID
---@return integer total
local function firstAndTotal(items)
    local itemIDs, total = addon.Utility.SortedKeys(items), 0
    for _, itemID in ipairs(itemIDs) do total = total + items[itemID] end
    return itemIDs[1], total
end

-- A new lockbox job id for `sender` (the job is stored only after the mail went out).
---@param sender string
---@param now integer
---@return string
function MailQueue.NewBoxJobID(sender, now) return sender .. ":" .. now .. ":" .. math.random(1000, 9999) end

-- The queue job that mails `boxes` ({ [itemID] = count }, 1..12 boxes) to `rogue` for the lockbox job `boxJobID`;
-- nil when invalid.
---@param boxJobID string
---@param rogue string
---@param boxes table<integer, integer>
---@param label string
---@param now integer
---@return MailJob|nil
function MailQueue.BoxMailJob(boxJobID, rogue, boxes, label, now)
    local rogueName = canonical(rogue)
    if not rogueName or type(boxes) ~= "table" or next(boxes) == nil then return nil end
    local firstItemID, total = firstAndTotal(boxes)
    if total > addon.Lockboxes.MAXIMUM_BOXES then return nil end
    local items = {}
    for itemID, count in pairs(boxes) do items[itemID] = count end
    return { id = boxJobID .. ":box", orderID = boxJobID, mode = "box", recipient = rogueName, recipeID = firstItemID,
        qty = total, label = label, items = items, createdAt = now }
end

-- The rogue's return mail for a lockbox job: `items` back to the job's sender; nil when there is nothing to return.
---@param boxJob BoxJob
---@param items table<integer, integer>
---@param label string
---@return MailJob|nil
function MailQueue.ReturnMailJob(boxJob, items, label)
    if type(items) ~= "table" or next(items) == nil then return nil end
    local firstItemID, total = firstAndTotal(items)
    local copy = {}
    for itemID, count in pairs(items) do copy[itemID] = count end
    return { id = boxJob.id .. ":boxret", orderID = boxJob.id, mode = "boxret", recipient = boxJob.s, recipeID = firstItemID,
        qty = math.min(total, 99), label = label, items = copy, createdAt = boxJob.t, auto = true }
end

---@alias BoxTimeoutMode "off"|"recommend"|"auto"

-- Brings my return mails up to date with my lockbox jobs as the rogue: a job whose boxes are all opened gets its
-- return mail; with `timeoutMode` "auto" a job past `timeoutDays` gets one too (unopened boxes plus the loot so far),
-- and its id is returned in `gaveUp` so the caller writes the `unopened` event. A return mail whose job closed, or is
-- gone, leaves the queue once it is closed itself. Returns whether the queue changed and the job ids given up.
---@param boxBoard BoxJobBoard
---@param myName string
---@param timeoutMode BoxTimeoutMode
---@param timeoutDays integer
---@param now integer
---@param label string
---@return boolean changed
---@return string[] gaveUp
function MailQueue:SyncBoxes(boxBoard, myName, timeoutMode, timeoutDays, now, label)
    local changed, gaveUp = false, {}
    if not (boxBoard and myName) then return false, gaveUp end
    local BoxJobs = addon.BoxJobs
    for index = #self.jobs, 1, -1 do
        local job = self.jobs[index]
        if job.mode == "boxret" then
            local boxJob = boxBoard:Get(job.orderID)
            local state = boxJob and BoxJobs.State(boxJob)
            if (not boxJob or state == "done" or state == "cancelled") and job.closed then
                table.remove(self.jobs, index); changed = true
            end
        end
    end
    for _, boxJob in ipairs(boxBoard:List(myName, false)) do
        if boxJob.r == myName and not self:Get(boxJob.id .. ":boxret") then
            local state = BoxJobs.State(boxJob)
            local withUnopened
            if state == "opened" then withUnopened = false
            elseif state == "unopened" then withUnopened = true
            elseif timeoutMode == "auto" and BoxJobs.TimedOut(boxJob, now, timeoutDays) then
                withUnopened = true
                gaveUp[#gaveUp + 1] = boxJob.id
            end
            if withUnopened ~= nil then
                local returnJob = MailQueue.ReturnMailJob(boxJob, (BoxJobs.ReturnPlan(boxJob, withUnopened)), label)
                if returnJob and self:Add(returnJob) then changed = true end
            end
        end
    end
    return changed, gaveUp
end

-- My jobs as the rogue the "Recommend" setting offers to send back: past the timeout, boxes still waiting, no return
-- mail queued yet.
---@param boxBoard BoxJobBoard
---@param myName string
---@param timeoutDays integer
---@param now integer
---@return BoxJob[]
function MailQueue:TimedOutBoxJobs(boxBoard, myName, timeoutDays, now)
    local found = {}
    if not (boxBoard and myName) then return found end
    for _, boxJob in ipairs(boxBoard:List(myName, false)) do
        if boxJob.r == myName and not self:Get(boxJob.id .. ":boxret") and addon.BoxJobs.TimedOut(boxJob, now, timeoutDays) then
            found[#found + 1] = boxJob
        end
    end
    return found
end

-- A mail of a lockbox job was taken out of my mailbox: the rogue taking the boxes writes `taken` (once), the sender
-- taking the return mail writes `done`. Returns the job (nil: not mine or unknown) and whether it changed.
---@param boxBoard BoxJobBoard
---@param pickup MailPickup
---@param myName string|nil
---@return BoxJob|nil
---@return boolean changed
function MailQueue.ApplyBoxPickup(boxBoard, pickup, myName)
    if not (boxBoard and myName) or type(pickup) ~= "table" then return nil, false end
    local boxJob, mode = boxBoard:FindByTag(pickup.tag)
    if not boxJob then return nil, false end
    local BoxJobs = addon.BoxJobs
    if mode == "box" and boxJob.r == myName then
        if BoxJobs.LastEvent(boxJob, "taken") then return boxJob, false end
        return boxJob, boxBoard:AddEvent(boxJob.id, "taken", myName) ~= nil
    end
    if mode == "boxret" and boxJob.s == myName then
        if BoxJobs.LastEvent(boxJob, "done") then return boxJob, false end
        return boxJob, boxBoard:AddEvent(boxJob.id, "done", myName) ~= nil
    end
    return nil, false
end

-- The prefix of the inbox key of an untagged mail with lockboxes (MailQueue.Pickups treats it like a tag).
MailQueue.UNTAGGED_BOX_PREFIX = "~"

-- What untagged mails with lockboxes still carry (lockboxes only), summed by sender, under the key
-- UNTAGGED_BOX_PREFIX .. sender; returned mails and mails with a tag left out. Merge into InboxTotals' result.
---@param mails InboxMail[]
---@return table<string, InboxTotal>
function MailQueue.UntaggedBoxTotals(mails)
    local totals = {}
    for _, mail in ipairs(mails or {}) do
        if not mail.returned and not MailQueue.ParseTag(mail.subject) and type(mail.sender) == "string" and mail.sender ~= "" then
            local tag = MailQueue.UNTAGGED_BOX_PREFIX .. mail.sender
            for itemID, count in pairs(mail.items or {}) do
                if addon.Lockboxes.IsLockbox(itemID) then
                    local key = tag .. "\0" .. mail.sender
                    local total = totals[key] or { tag = tag, sender = mail.sender, items = {} }
                    total.items[itemID] = (total.items[itemID] or 0) + count
                    totals[key] = total
                end
            end
        end
    end
    return totals
end

-- The inbox key a take of `mail` marks: its tag, or for an untagged mail with lockboxes the untagged key; nil when
-- neither.
---@param mail InboxMail|nil
---@return string|nil
function MailQueue.TakeKey(mail)
    if type(mail) ~= "table" or mail.returned then return nil end
    local tag = MailQueue.ParseTag(mail.subject)
    if tag then return tag end
    for itemID in pairs(mail.items or {}) do
        if addon.Lockboxes.IsLockbox(itemID) and type(mail.sender) == "string" and mail.sender ~= "" then
            return MailQueue.UNTAGGED_BOX_PREFIX .. mail.sender
        end
    end
    return nil
end

-- I took lockboxes out of an untagged mail: they become a lockbox job of mine (BoxJobs:Adopt) with the mail's sender.
-- nil when the pickup holds no lockbox or the sender is me.
---@param boxBoard BoxJobBoard
---@param pickup MailPickup
---@param myName string|nil
---@return BoxJob|nil
function MailQueue.AdoptBoxPickup(boxBoard, pickup, myName)
    if not (boxBoard and myName) or type(pickup) ~= "table" then return nil end
    local sender = canonical(pickup.sender)
    if not sender or sender == myName then return nil end
    local boxes, total = {}, 0
    for itemID, count in pairs(pickup.items or {}) do
        if addon.Lockboxes.IsLockbox(itemID) then boxes[itemID] = count; total = total + count end
    end
    if total == 0 or total > addon.Lockboxes.MAXIMUM_BOXES then return nil end
    return boxBoard:Adopt(sender, myName, boxes)
end

------------------------------------------------------------------ mail tags (pickup tracking)
-- A queued mail's subject ends with "[#xxxxxx]": a code of the order id and the mail kind, the same on every client, so
-- the recipient's client finds the order when the items are taken out (Core/Game/MailReceiver.lua).

local TAG_ALPHABET = "0123456789abcdefghijklmnopqrstuvwxyz"
local TAG_LENGTH, TAG_MODULUS = 6, 2147483647
MailQueue.SUBJECT_BYTES = 64

---@param orderID string
---@param mode MailMode
---@return string six characters of [0-9a-z]
function MailQueue.Tag(orderID, mode)
    local text = tostring(orderID) .. ":" .. tostring(mode)
    local hash = 5381
    for index = 1, #text do hash = (hash * 33 + text:byte(index)) % TAG_MODULUS end
    local characters = {}
    for index = TAG_LENGTH, 1, -1 do
        local digit = hash % 36
        characters[index] = TAG_ALPHABET:sub(digit + 1, digit + 1)
        hash = (hash - digit) / 36
    end
    return table.concat(characters)
end

---@param subject any
---@return string|nil tag
function MailQueue.ParseTag(subject)
    if type(subject) ~= "string" then return nil end
    return subject:match("%[#([0-9a-z][0-9a-z][0-9a-z][0-9a-z][0-9a-z][0-9a-z])%]")
end

-- `text` with the tag appended, at most SUBJECT_BYTES bytes: the text is cut (never inside a character), never the tag.
---@param text string
---@param tag string
---@return string
function MailQueue.TaggedSubject(text, tag)
    local suffix = " [#" .. tag .. "]"
    return addon.Utility.TruncateUtf8(text, MailQueue.SUBJECT_BYTES - #suffix) .. suffix
end

---@class InboxMail
---@field subject string
---@field sender string
---@field returned boolean
---@field items table<integer, integer> itemID -> count still attached

---@class InboxTotal
---@field tag string
---@field sender string
---@field items table<integer, integer>

-- What the tagged mails of the inbox still carry, summed by tag and sender (returned mails left out).
---@param mails InboxMail[]
---@return table<string, InboxTotal>
function MailQueue.InboxTotals(mails)
    local totals = {}
    for _, mail in ipairs(mails or {}) do
        local tag = MailQueue.ParseTag(mail.subject)
        if tag and not mail.returned and type(mail.sender) == "string" and mail.sender ~= "" then
            local key = tag .. "\0" .. mail.sender
            local total = totals[key] or { tag = tag, sender = mail.sender, items = {} }
            for itemID, count in pairs(mail.items or {}) do total.items[itemID] = (total.items[itemID] or 0) + count end
            totals[key] = total
        end
    end
    return totals
end

---@class MailPickup
---@field tag string
---@field sender string
---@field items table<integer, integer> taken out

-- What was taken out between two inbox readings, only for tags the player was taking items from (a mail that is
-- returned or expires also leaves the inbox, but nobody took it).
---@param before table<string, InboxTotal>
---@param after table<string, InboxTotal>
---@param taking table<string, any> tags the player is taking items from
---@return MailPickup[]
function MailQueue.Pickups(before, after, taking)
    local pickups = {}
    for key, total in pairs(before or {}) do
        if taking[total.tag] then
            local remaining = (after[key] or { items = {} }).items
            local taken = {}
            for itemID, count in pairs(total.items) do
                local difference = count - (remaining[itemID] or 0)
                if difference > 0 then taken[itemID] = difference end
            end
            if next(taken) then pickups[#pickups + 1] = { tag = total.tag, sender = total.sender, items = taken } end
        end
    end
    table.sort(pickups, function(left, right)
        if left.tag ~= right.tag then return left.tag < right.tag end
        return left.sender < right.sender
    end)
    return pickups
end

-- I (`myName`) took the items of a tagged mail out: records the pickup on its order when I am the one the mail was
-- for (the requester for the crafted item, a crafter with a claim for reagents); the crafted item also closes the
-- order as done while it is open. Returns the order (nil: not mine or unknown) and whether it was closed.
---@param orderBoard OrderBoard
---@param pickup MailPickup
---@param myName string|nil
---@return Order|nil
---@return boolean closed
function MailQueue.ApplyPickup(orderBoard, pickup, myName)
    if not myName or type(pickup) ~= "table" then return nil, false end
    local order, mode = orderBoard:FindByTag(pickup.tag)
    if not order then return nil, false end
    if mode == "item" and order.requester ~= myName then return nil, false end
    if mode == "mats" and not order.claims[myName] then return nil, false end
    local entry = orderBoard:RecordPickup(order.id, { m = mode, b = myName, r = canonical(pickup.sender) or pickup.sender,
        i = MailQueue.FlatItems(pickup.items) })
    if not entry then return nil, false end
    local closed = false
    if mode == "item" and not order.closed then closed = orderBoard:Close(order.id, myName, "done") ~= nil end
    return order, closed
end

-- What a sent mail carried (by item) is taken off the job; returns false when the job is done (closed as "sent").
---@param jobID string
---@param sentCounts table<integer, integer>
---@return boolean jobRemains
function MailQueue:ApplySent(jobID, sentCounts)
    local job = self:Get(jobID)
    if not job then return false end
    for itemID, sent in pairs(sentCounts) do
        local remaining = job.items[itemID]
        if remaining and sent > 0 then
            remaining = remaining - sent
            job.items[itemID] = remaining > 0 and remaining or nil
            job.partial = true
        end
    end
    if next(job.items) == nil then
        job.closed = job.closed or "sent"
        return false
    end
    return true
end

---@param itemMap table<integer, any>
---@return integer[]
local function sortedItemIDs(itemMap)
    local itemIDs = {}
    for itemID in pairs(itemMap) do itemIDs[#itemIDs + 1] = itemID end
    table.sort(itemIDs)
    return itemIDs
end

-- How to fill one mail for `job` from the bags: whole stacks that fit the remaining need first (biggest first), then
-- the rest split from a bigger stack into a free bag slot. Stops at `attachmentLimit` actions.
---@param job MailJob
---@param bagStacks BagStack[]
---@param freeBagSlots integer
---@param attachmentLimit integer attachment slots still free in the mail
---@return MailPlan
function MailQueue.Plan(job, bagStacks, freeBagSlots, attachmentLimit)
    local plan = { actions = {}, attached = {}, missing = {}, deferred = {}, bound = {}, noFreeSlot = false }
    local slotsLeft, freeLeft = attachmentLimit, freeBagSlots
    for _, itemID in ipairs(sortedItemIDs(job.items)) do
        local need = job.items[itemID]
        local usable, usableTotal = {}, 0
        for _, bagStack in ipairs(bagStacks) do
            if bagStack.itemID == itemID then
                if bagStack.bound == true then plan.bound[itemID] = true
                elseif not bagStack.locked and bagStack.count > 0 then
                    usable[#usable + 1] = bagStack
                    usableTotal = usableTotal + bagStack.count
                end
            end
        end
        table.sort(usable, function(left, right)
            if left.count ~= right.count then return left.count > right.count end
            if left.bag ~= right.bag then return left.bag < right.bag end
            return left.slot < right.slot
        end)
        local remaining, used, limitReached, slotShortage = need, {}, false, false
        for index, bagStack in ipairs(usable) do
            if remaining <= 0 then break end
            if bagStack.count <= remaining then
                if slotsLeft <= 0 then limitReached = true break end
                plan.actions[#plan.actions + 1] = { kind = "whole", bag = bagStack.bag, slot = bagStack.slot, itemID = itemID, count = bagStack.count }
                remaining, slotsLeft, used[index] = remaining - bagStack.count, slotsLeft - 1, true
            end
        end
        if remaining > 0 and not limitReached then
            for index, bagStack in ipairs(usable) do
                if not used[index] and bagStack.count > remaining then
                    if slotsLeft <= 0 then limitReached = true
                    elseif freeLeft <= 0 then slotShortage = true
                    else
                        plan.actions[#plan.actions + 1] = { kind = "split", bag = bagStack.bag, slot = bagStack.slot, itemID = itemID, count = remaining }
                        remaining, slotsLeft, freeLeft = 0, slotsLeft - 1, freeLeft - 1
                    end
                    break
                end
            end
        end
        local attached = need - remaining
        if attached > 0 then plan.attached[itemID] = attached end
        if remaining > 0 then
            local available = math.min(need, usableTotal) - attached
            if limitReached and available > 0 then
                plan.deferred[itemID] = available
                if remaining - available > 0 then plan.missing[itemID] = remaining - available end
            else
                plan.missing[itemID] = remaining
            end
            if slotShortage then plan.noFreeSlot = true end
        end
    end
    return plan
end

---@param job any
---@return MailJob|nil
local function sanitizeJob(job)
    local Utility = addon.Utility
    if type(job) ~= "table" then return nil end
    if not Utility.CleanString(job.id, 120) or not Utility.CleanString(job.orderID, 100) then return nil end
    if job.mode ~= "mats" and job.mode ~= "item" and job.mode ~= "box" and job.mode ~= "boxret" then return nil end
    if not Utility.IsSafeName(job.recipient) then return nil end
    if not Utility.SafeInteger(job.recipeID, 1, 2147483647) or not Utility.SafeInteger(job.qty, 1, 99) then return nil end
    local label = job.label
    if label ~= nil and (not Utility.CleanString(label, 100) or label:find("|", 1, true)) then return nil end
    if type(job.items) ~= "table" then return nil end
    local items, itemCount = {}, 0
    for itemID, amount in pairs(job.items) do
        itemCount = itemCount + 1
        if itemCount > MAXIMUM_ITEMS_PER_JOB then return nil end
        if not Utility.SafeInteger(itemID, 1, 2147483647) or not Utility.SafeInteger(amount, 1, MAXIMUM_AMOUNT) then return nil end
        items[itemID] = amount
    end
    local closed = CLOSE_KINDS[job.closed] and job.closed or nil
    if itemCount == 0 and not closed then return nil end
    return { id = job.id, orderID = job.orderID, mode = job.mode, recipient = job.recipient, recipeID = job.recipeID,
        qty = job.qty, label = label or ("#" .. job.recipeID), items = items,
        createdAt = Utility.SafeInteger(job.createdAt, 0, 2147483647) and job.createdAt or 0,
        closed = closed, partial = job.partial == true or nil, auto = job.auto == true or nil }
end

-- Re-validates db.mailQueue on load (allow-list copy); returns the number of dropped entries.
---@param savedVariables table
---@return integer droppedCount
function MailQueue.SanitizePersisted(savedVariables)
    local droppedCount = 0
    if type(savedVariables.mailQueue) ~= "table" then
        savedVariables.mailQueue = {}
        return 0
    end
    local clean = {}
    for characterName, jobs in pairs(savedVariables.mailQueue) do
        if type(characterName) == "string" and addon.Utility.IsSafeName(characterName) and type(jobs) == "table" then
            local cleanJobs, seen = {}, {}
            for _, job in ipairs(jobs) do
                local cleanJob = sanitizeJob(job)
                if cleanJob and not seen[cleanJob.id] and #cleanJobs < MAXIMUM_JOBS then
                    cleanJobs[#cleanJobs + 1], seen[cleanJob.id] = cleanJob, true
                else
                    droppedCount = droppedCount + 1
                end
            end
            clean[characterName] = cleanJobs
        else
            droppedCount = droppedCount + 1
        end
    end
    savedVariables.mailQueue = clean
    return droppedCount
end
