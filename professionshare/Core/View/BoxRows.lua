local addonName, addon = ...

-- What the lockbox list and the job window show (UI/LockboxPanel.lua, UI/BoxWindow.lua): one row per job with its
-- state, boxes and the buttons it offers, and a job's history as message-style rows. Pure: item names come from the
-- caller (Api.ItemName), texts from addon.Text.

---@class BoxRowsModule
local BoxRows = {}
addon.BoxRows = BoxRows

local SECONDS_PER_DAY = 86400
-- the sender's "no progress" flag, independent of the rogue's timeout setting
BoxRows.NO_PROGRESS_DAYS = 7

---@param itemID integer
---@param itemName fun(itemID: integer): string|nil
---@return string
local function nameOf(itemID, itemName)
    return (itemName and itemName(itemID)) or ("#" .. itemID)
end

-- "2x Iron Lockbox, 1x Heavy Bronze Lockbox" in item id order
---@param flat integer[]|nil { itemID, count, ... }
---@param itemName fun(itemID: integer): string|nil
---@return string
function BoxRows.ItemsText(flat, itemName)
    local parts = {}
    for index = 1, #(flat or {}), 2 do parts[#parts + 1] = flat[index + 1] .. "x " .. nameOf(flat[index], itemName) end
    return table.concat(parts, ", ")
end

-- copper as "1g 2s 3c" (zero parts left out; "0c" for none)
---@param copper integer|nil
---@return string
function BoxRows.MoneyText(copper)
    copper = math.max(0, math.floor(tonumber(copper) or 0))
    local gold, silver, rest = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. "g" end
    if silver > 0 then parts[#parts + 1] = silver .. "s" end
    if rest > 0 or #parts == 0 then parts[#parts + 1] = rest .. "c" end
    return table.concat(parts, " ")
end

-- the state as the player reads it
---@param job BoxJob
---@return string
function BoxRows.StateText(job)
    local Text = addon.Text
    local state, unlocked, total = addon.BoxJobs.State(job)
    if state == "unlocking" then return addon.Locale.Format(Text["Unlocking {unlocked}/{total}"], { unlocked = unlocked, total = total }) end
    local labels = { sent = Text["Sent"], taken = Text["Taken by the rogue"], unlocked = Text["All unlocked, return mail next"],
        unopened = Text["Coming back, not all unlocked"], returned = Text["Returned"], done = Text["Done"], cancelled = Text["Cancelled"] }
    return labels[state] or state
end

-- { itemID = count } or a flat { itemID, count, ... } list as slots in item id order
---@param items table<integer, integer>|integer[]|nil
---@param isFlat boolean
---@return { itemID: integer, count: integer }[]
function BoxRows.Slots(items, isFlat)
    local slots = {}
    if isFlat then
        for index = 1, #(items or {}), 2 do slots[#slots + 1] = { itemID = items[index], count = items[index + 1] } end
    else
        for itemID, count in pairs(items or {}) do slots[#slots + 1] = { itemID = itemID, count = count } end
    end
    table.sort(slots, function(left, right) return left.itemID < right.itemID end)
    return slots
end

-- The job's boxes as slots in item id order, each kind split into the unlocked ones and those still locked
-- (`locked` set): { itemID, count, locked }.
---@param job BoxJob
---@return { itemID: integer, count: integer, locked: boolean }[]
function BoxRows.BoxSlots(job)
    local lockedLeft = addon.BoxJobs.Remaining(job)
    local slots = {}
    for _, slot in ipairs(BoxRows.Slots(job.bx, true)) do
        local locked = math.min(lockedLeft[slot.itemID] or 0, slot.count)
        if slot.count > locked then slots[#slots + 1] = { itemID = slot.itemID, count = slot.count - locked, locked = false } end
        if locked > 0 then slots[#slots + 1] = { itemID = slot.itemID, count = locked, locked = true } end
    end
    return slots
end

-- once the rogue is done the boxes travel back to the sender
local COMING_BACK = { unlocked = true, unopened = true, returned = true, done = true }

---@class BoxJobRow
---@field id string
---@field isSender boolean
---@field other string the rogue (for the sender) or the sender (for the rogue)
---@field stateText string
---@field boxesText string
---@field closed boolean
---@field noProgress boolean the sender's flag: nothing happened for NO_PROGRESS_DAYS while boxes wait
---@field canCancel boolean the sender may cancel (no progress, still waiting)
---@field canReturnUnopened boolean the rogue may send the boxes back before all are unlocked
---@field direction "in"|"out" which way the boxes move, seen from me: to the rogue, then back to the sender
---@field slots { itemID: integer, count: integer, locked: boolean }[] the job's boxes, unlocked and still locked

-- One row per job I take part in, in BoxJobs:List order.
---@param jobs BoxJob[]
---@param me string
---@param now integer
---@param itemName fun(itemID: integer): string|nil
---@return BoxJobRow[]
function BoxRows.Build(jobs, me, now, itemName)
    local BoxJobs, rows = addon.BoxJobs, {}
    for _, job in ipairs(jobs or {}) do
        local isSender = job.s == me
        local state = BoxJobs.State(job)
        local waiting = state == "sent" or state == "taken" or state == "unlocking"
        local noProgress = isSender and BoxJobs.TimedOut(job, now, BoxRows.NO_PROGRESS_DAYS)
        local isComingBack = COMING_BACK[state] == true
        local isOutgoing = (isSender and not isComingBack) or (not isSender and isComingBack)
        rows[#rows + 1] = { id = job.id, isSender = isSender, other = isSender and job.r or job.s,
            direction = isOutgoing and "out" or "in", slots = BoxRows.BoxSlots(job),
            stateText = BoxRows.StateText(job), boxesText = BoxRows.ItemsText(job.bx, itemName),
            closed = BoxJobs.IsClosed(job), noProgress = noProgress, canCancel = isSender and noProgress,
            canReturnUnopened = (not isSender) and waiting and next(BoxJobs.Remaining(job)) ~= nil and state ~= "sent" }
    end
    return rows
end

---@class BoxRogueAction
---@field kind "unlock"|"fill"|"filling"|"send"
---@field left? integer boxes still locked (unlock)

-- The one action a job row offers me as its rogue: Unlock while a taken mail's boxes are locked, then Create mail
-- (fill the return mail), then Send. `returnMail` is the job's queued return mail (nil: not planned), `form` what the
-- Send Mail form holds of it. nil when there is nothing to do (boxes still in the mailbox, return mail sent, closed).
---@param job BoxJob
---@param returnMail MailJob|nil
---@param form "ready"|"filling"|nil
---@return BoxRogueAction|nil
function BoxRows.RogueAction(job, returnMail, form)
    local state = addon.BoxJobs.State(job)
    if state == "taken" or state == "unlocking" then return { kind = "unlock", left = addon.BoxJobs.LockedCount(job) } end
    if (state ~= "unlocked" and state ~= "unopened") or not returnMail or returnMail.closed then return nil end
    if form == "ready" then return { kind = "send" } end
    if form == "filling" then return { kind = "filling" } end
    return { kind = "fill" }
end

---@class BoxHistoryRow
---@field who string
---@field t integer
---@field text string

-- The job's history, oldest first: every event and every unlocked box (a box opened by a client before 2.7.0 with
-- its items and copper).
---@param job BoxJob
---@param itemName fun(itemID: integer): string|nil
---@return BoxHistoryRow[]
function BoxRows.History(job, itemName)
    local Text, Format = addon.Text, addon.Locale.Format
    local labels = { sent = Text["sent the lockboxes"], taken = Text["took the lockboxes out of the mail"],
        unopened = Text["sends the lockboxes back, not all unlocked"], returned = Text["sent the lockboxes back"],
        done = Text["took the return mail"], cancel = Text["cancelled the job"] }
    local rows = {}
    for _, event in ipairs(job.ev or {}) do rows[#rows + 1] = { who = event.b, t = event.t, text = labels[event.k] or event.k } end
    for _, loot in ipairs(job.lt or {}) do
        local text
        if loot.i or loot.c then
            local held = BoxRows.ItemsText(loot.i, itemName)
            if loot.c then held = (held ~= "" and (held .. ", ") or "") .. BoxRows.MoneyText(loot.c) end
            text = Format(Text["opened {box}: {contents}"], { box = nameOf(loot.x, itemName), contents = held })
        else
            text = Format(Text["unlocked {box}"], { box = nameOf(loot.x, itemName) })
        end
        rows[#rows + 1] = { who = loot.b, t = loot.t, text = text }
    end
    table.sort(rows, function(left, right)
        if left.t ~= right.t then return left.t < right.t end
        return left.text < right.text
    end)
    return rows
end

-- what still waits for me as the rogue: boxes in the mail or the bags, or a return mail to send
local ROGUE_TODO = { sent = true, taken = true, unlocking = true, unlocked = true, unopened = true }

-- The rogue's notification count: my jobs as the rogue that wait for me (boxes to take or unlock, a return to send).
---@param jobs BoxJob[]
---@param me string
---@return integer
function BoxRows.RogueTodo(jobs, me)
    local count = 0
    for _, job in ipairs(jobs or {}) do
        if job.r == me and ROGUE_TODO[(addon.BoxJobs.State(job))] then count = count + 1 end
    end
    return count
end

-- Whether the lockbox counts show on the mailbox tabs (db.ui.boxNotify; on unless switched off).
---@param ui table|nil
---@return boolean
function BoxRows.NotifyOn(ui)
    return not (type(ui) == "table" and ui.boxNotify == false)
end

---@param ui table
---@param isOn boolean
function BoxRows.SetNotify(ui, isOn)
    if type(ui) ~= "table" then return end
    if isOn then ui.boxNotify = nil else ui.boxNotify = false end
end

-- "3 days ago", "5 h ago", "just now"
---@param seconds integer
---@return string
function BoxRows.AgoText(seconds)
    local Text, Format = addon.Text, addon.Locale.Format
    if seconds >= 2 * SECONDS_PER_DAY then return Format(Text["{n} days ago"], { n = math.floor(seconds / SECONDS_PER_DAY) }) end
    if seconds >= SECONDS_PER_DAY then return Text["1 day ago"] end
    if seconds >= 3600 then return Format(Text["{n} h ago"], { n = math.floor(seconds / 3600) }) end
    if seconds >= 60 then return Format(Text["{n} min ago"], { n = math.floor(seconds / 60) }) end
    return Text["just now"]
end
