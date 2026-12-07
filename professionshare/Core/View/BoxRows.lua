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
    local state, opened, total = addon.BoxJobs.State(job)
    if state == "opening" then return addon.Locale.Format(Text["Opening {opened}/{total}"], { opened = opened, total = total }) end
    local labels = { sent = Text["Sent"], taken = Text["Taken by the rogue"], opened = Text["All opened, return mail next"],
        unopened = Text["Coming back unopened"], returned = Text["Returned"], done = Text["Done"], cancelled = Text["Cancelled"] }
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

-- what comes back once the rogue is done: these states show the loot (and, for unopened, the boxes) instead of the boxes
local COMING_BACK = { opened = true, unopened = true, returned = true, done = true }

---@class BoxJobRow
---@field id string
---@field isSender boolean
---@field other string the rogue (for the sender) or the sender (for the rogue)
---@field stateText string
---@field boxesText string
---@field closed boolean
---@field noProgress boolean the sender's flag: nothing happened for NO_PROGRESS_DAYS while boxes wait
---@field canCancel boolean the sender may cancel (no progress, still waiting)
---@field canReturnUnopened boolean the rogue may send back the boxes not opened yet
---@field direction "in"|"out" what moves, seen from me: the boxes to the rogue, then the loot back to the sender
---@field slots { itemID: integer, count: integer }[] the boxes on the way out, or what comes back
---@field copper integer the copper found (0 while nothing comes back)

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
        local waiting = state == "sent" or state == "taken" or state == "opening"
        local noProgress = isSender and BoxJobs.TimedOut(job, now, BoxRows.NO_PROGRESS_DAYS)
        local isComingBack = COMING_BACK[state] == true
        local slots, copper = BoxRows.Slots(job.bx, true), 0
        if isComingBack then
            local items, found = BoxJobs.ReturnPlan(job, state == "unopened")
            slots, copper = BoxRows.Slots(items, false), found or 0
        end
        local isOutgoing = (isSender and not isComingBack) or (not isSender and isComingBack)
        rows[#rows + 1] = { id = job.id, isSender = isSender, other = isSender and job.r or job.s,
            direction = isOutgoing and "out" or "in", slots = slots, copper = copper,
            stateText = BoxRows.StateText(job), boxesText = BoxRows.ItemsText(job.bx, itemName),
            closed = BoxJobs.IsClosed(job), noProgress = noProgress, canCancel = isSender and noProgress,
            canReturnUnopened = (not isSender) and waiting and next(BoxJobs.Remaining(job)) ~= nil and state ~= "sent" }
    end
    return rows
end

---@class BoxHistoryRow
---@field who string
---@field t integer
---@field text string

-- The job's history, oldest first: every event and every opened box (box name, items, copper).
---@param job BoxJob
---@param itemName fun(itemID: integer): string|nil
---@return BoxHistoryRow[]
function BoxRows.History(job, itemName)
    local Text, Format = addon.Text, addon.Locale.Format
    local labels = { sent = Text["sent the lockboxes"], taken = Text["took the lockboxes out of the mail"],
        unopened = Text["sends the unopened lockboxes back"], returned = Text["sent the contents back"],
        done = Text["took the return mail"], cancel = Text["cancelled the job"] }
    local rows = {}
    for _, event in ipairs(job.ev or {}) do rows[#rows + 1] = { who = event.b, t = event.t, text = labels[event.k] or event.k } end
    for _, loot in ipairs(job.lt or {}) do
        local held = BoxRows.ItemsText(loot.i, itemName)
        if loot.c then held = (held ~= "" and (held .. ", ") or "") .. BoxRows.MoneyText(loot.c) end
        if held == "" then held = Text["nothing"] end
        rows[#rows + 1] = { who = loot.b, t = loot.t,
            text = Format(Text["opened {box}: {contents}"], { box = nameOf(loot.x, itemName), contents = held }) }
    end
    table.sort(rows, function(left, right)
        if left.t ~= right.t then return left.t < right.t end
        return left.text < right.text
    end)
    return rows
end

-- what still waits for me as the rogue: boxes in the mail or the bags, or a return mail to send
local ROGUE_TODO = { sent = true, taken = true, opening = true, opened = true, unopened = true }

-- The rogue's notification count: my jobs as the rogue that wait for me (boxes to take or open, a return to send).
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
