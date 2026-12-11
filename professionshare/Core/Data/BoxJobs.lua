local addonName, addon = ...

-- Lockbox jobs: lockboxes one member mailed to a guild rogue, who unlocks them and mails them back; a merge-able record
-- like an order (message arrival order never matters). The fixed part (id, sender, rogue, created, boxes) is set by the
-- id; the history (ev) and the box entries (lt: one per unlocked box) are lists that merge as unions. Each entry kind
-- has one author: the sender writes sent, done and cancel; the rogue writes taken, unopened, returned and every box
-- entry. An entry by anyone else is dropped on read. The field names are the wire and saved-data format and stay as
-- they are (a box entry may still carry `i` and `c`: clients before 2.7.0 opened the boxes and logged what they held).
-- Pure: no WoW calls.

---@class BoxEvent
---@field k "sent"|"taken"|"unopened"|"returned"|"done"|"cancel"
---@field b string who
---@field t integer server time

-- one box of the job unlocked by the rogue
---@class BoxLoot
---@field b string the rogue
---@field t integer server time
---@field x integer the box's item id
---@field i? integer[] what the opened box held { itemID, count, ... } (written by clients before 2.7.0 only)
---@field c? integer copper the opened box held (clients before 2.7.0 only)

---@class BoxJob
---@field id string "Sender-Realm:createdAt:random"
---@field s string sender
---@field r string rogue
---@field t integer created (server time)
---@field bx integer[] flat box list { itemID, count, ... }
---@field ev? BoxEvent[] oldest first
---@field lt? BoxLoot[] oldest first

---@alias BoxJobState "sent"|"taken"|"unlocking"|"unlocked"|"unopened"|"returned"|"done"|"cancelled"

---@class BoxJobBoard
---@field db table<string, BoxJob>
---@field now fun(): integer
local BoxJobs = {}
BoxJobs.__index = BoxJobs
addon.BoxJobs = BoxJobs

local SECONDS_PER_DAY = 86400
local MAXIMUM_ID_BYTES, MAXIMUM_EVENTS, MAXIMUM_INCOMING = 80, 30, 120
local MAXIMUM_LOOT_ENTRIES, MAXIMUM_LOOT_ITEMS, MAXIMUM_LOOT_COUNT = 24, 16, 10000
local MAXIMUM_COPPER = 100000000
local MAXIMUM_ID = 2147483647
BoxJobs.DIGEST_SIZE = 50
-- Guild-wide reset of the lockbox jobs: a job created before this server time is dropped on load and refused from any
-- peer, so older builds that still hold one cannot push it back. Raise it to the release day to clear stale jobs again
-- (2.8.1: 2026-12-11 00:00 UTC, jobs from 2.6.0 to 2.8.0 had gone stale after the updates).
BoxJobs.RESET_BEFORE = 1796947200
BoxJobs.MAXIMUM_LOOT_ENTRIES = MAXIMUM_LOOT_ENTRIES

-- who may write each event kind
---@type table<string, "s"|"r">
local AUTHOR_OF = { sent = "s", done = "s", cancel = "s", taken = "r", unopened = "r", returned = "r" }
BoxJobs.AUTHOR_OF = AUTHOR_OF

---@param now fun(): integer server time
---@param backingTable? table<string, BoxJob>
---@return BoxJobBoard
function BoxJobs.New(now, backingTable)
    return setmetatable({ db = backingTable or {}, now = now }, BoxJobs)
end

------------------------------------------------------------------ reading untrusted jobs

-- { itemID, count, ... } of positive integers, at most `maximumPairs` pairs and counts up to `maximumCount`; nil and
-- false when malformed, nil and true when absent or empty.
---@param list any
---@param maximumPairs integer
---@param maximumCount integer
---@return integer[]|nil
---@return boolean ok
local function flatList(list, maximumPairs, maximumCount)
    if list == nil then return nil, true end
    local Utility = addon.Utility
    if type(list) ~= "table" or #list % 2 ~= 0 or #list > maximumPairs * 2 then return nil, false end
    local clean = {}
    for index = 1, #list, 2 do
        if not Utility.SafeInteger(list[index], 1, MAXIMUM_ID) or not Utility.SafeInteger(list[index + 1], 1, maximumCount) then
            return nil, false
        end
        clean[#clean + 1], clean[#clean + 2] = list[index], list[index + 1]
    end
    if #clean == 0 then return nil, true end
    return clean, true
end

-- flat { itemID, count, ... } -> { [itemID] = summed count }
---@param list integer[]|nil
---@return table<integer, integer>
local function itemMap(list)
    local map = {}
    for index = 1, #(list or {}), 2 do map[list[index]] = (map[list[index]] or 0) + list[index + 1] end
    return map
end
BoxJobs.ItemMap = itemMap

-- { [itemID] = count } -> flat list sorted by item id
---@param map table<integer, integer>|nil
---@return integer[]|nil
local function flatOf(map)
    local itemIDs = addon.Utility.SortedKeys(map or {})
    local flat = {}
    for _, itemID in ipairs(itemIDs) do
        if map[itemID] > 0 then flat[#flat + 1], flat[#flat + 2] = itemID, map[itemID] end
    end
    return #flat > 0 and flat or nil
end
BoxJobs.FlatOf = flatOf

---@param event BoxEvent
---@return string
local function eventKey(event) return event.k .. "\0" .. event.b .. "\0" .. event.t end
---@param loot BoxLoot
---@return string
local function lootKey(loot) return loot.x .. "\0" .. loot.b .. "\0" .. loot.t end

-- newest `limit` entries, oldest first, one per key, in the same order on every client
---@param entries table[]
---@param keyOf fun(entry: table): string
---@param limit integer
---@return table[]
local function normalize(entries, keyOf, limit)
    table.sort(entries, function(left, right)
        if left.t ~= right.t then return left.t < right.t end
        return keyOf(left) < keyOf(right)
    end)
    local unique, seen = {}, {}
    for _, entry in ipairs(entries) do
        local key = keyOf(entry)
        if not seen[key] then seen[key] = true; unique[#unique + 1] = entry end
    end
    while #unique > limit do table.remove(unique, 1) end
    return unique
end

---@param stored table[]|nil
---@param incoming table[]|nil
---@param keyOf fun(entry: table): string
---@param limit integer
---@return table[]|nil merged
---@return boolean changed
local function mergeLists(stored, incoming, keyOf, limit)
    if not incoming then return stored, false end
    local combined = {}
    for _, entry in ipairs(stored or {}) do combined[#combined + 1] = entry end
    for _, entry in ipairs(incoming) do combined[#combined + 1] = entry end
    local merged = normalize(combined, keyOf, limit)
    local changed = #merged ~= #(stored or {})
    if not changed then
        for index, entry in ipairs(merged) do
            if keyOf(entry) ~= keyOf(stored[index]) then changed = true break end
        end
    end
    return merged, changed
end

-- Allow-list copy of the event list: known kinds by their author only. Returns the list (nil when empty) and how many
-- entries were dropped.
---@param list any
---@param job { s: string, r: string, bx: integer[] }
---@return BoxEvent[]|nil
---@return integer dropped
local function readEvents(list, job)
    if type(list) ~= "table" then return nil, 0 end
    local Utility, horizon = addon.Utility, addon.Store.Horizon()
    local clean, dropped = {}, 0
    for index = math.max(1, #list - MAXIMUM_INCOMING + 1), #list do
        local entry = list[index]
        local author = type(entry) == "table" and AUTHOR_OF[entry.k]
        if author and Utility.IsSafeName(entry.b) and entry.b == job[author] and Utility.SafeInteger(entry.t, 0, horizon) then
            clean[#clean + 1] = { k = entry.k, b = entry.b, t = entry.t }
        else
            dropped = dropped + 1
        end
    end
    if #clean == 0 then return nil, dropped end
    return normalize(clean, eventKey, MAXIMUM_EVENTS), dropped
end

-- Allow-list copy of the box entries: by the rogue, for a box the job holds; items and copper (older clients) bounded.
---@param list any
---@param job { s: string, r: string, bx: integer[] }
---@return BoxLoot[]|nil
---@return integer dropped
local function readLoot(list, job)
    if type(list) ~= "table" then return nil, 0 end
    local Utility, horizon = addon.Utility, addon.Store.Horizon()
    local boxes = itemMap(job.bx)
    local clean, dropped = {}, 0
    for index = math.max(1, #list - MAXIMUM_INCOMING + 1), #list do
        local entry = list[index]
        local ok = type(entry) == "table" and entry.b == job.r and Utility.SafeInteger(entry.t, 0, horizon)
            and Utility.SafeInteger(entry.x, 1, MAXIMUM_ID) and boxes[entry.x] ~= nil
            and (entry.c == nil or Utility.SafeInteger(entry.c, 0, MAXIMUM_COPPER) ~= nil)
        local items, itemsOk
        if ok then items, itemsOk = flatList(entry.i, MAXIMUM_LOOT_ITEMS, MAXIMUM_LOOT_COUNT) end
        if ok and itemsOk then
            clean[#clean + 1] = { b = entry.b, t = entry.t, x = entry.x, i = items, c = entry.c ~= 0 and entry.c or nil }
        else
            dropped = dropped + 1
        end
    end
    if #clean == 0 then return nil, dropped end
    return normalize(clean, lootKey, MAXIMUM_LOOT_ENTRIES), dropped
end

-- Allow-list copy of a job (remote or persisted), or nil; and how many history or loot entries were dropped.
-- Timestamps may not lie in the future (Store.Horizon). The box list holds 1..MAXIMUM_BOXES boxes.
---@param job any
---@return BoxJob|nil
---@return integer dropped
local function sanitize(job)
    local Utility = addon.Utility
    if type(job) ~= "table" then return nil, 0 end
    if not Utility.CleanString(job.id, MAXIMUM_ID_BYTES) or job.id == "" then return nil, 0 end
    if not Utility.IsSafeName(job.s) or not Utility.IsSafeName(job.r) or job.s == job.r then return nil, 0 end
    if not Utility.SafeInteger(job.t, 0, addon.Store.Horizon()) or job.t < BoxJobs.RESET_BEFORE then return nil, 0 end
    local maximumBoxes = addon.Lockboxes.MAXIMUM_BOXES
    local boxes, boxesOk = flatList(job.bx, maximumBoxes, maximumBoxes)
    if not boxesOk or not boxes then return nil, 0 end
    local boxCount = 0
    for index = 2, #boxes, 2 do boxCount = boxCount + boxes[index] end
    if boxCount > maximumBoxes then return nil, 0 end
    local fixed = { s = job.s, r = job.r, bx = boxes }
    local events, droppedEvents = readEvents(job.ev, fixed)
    local loot, droppedLoot = readLoot(job.lt, fixed)
    return { id = job.id, s = job.s, r = job.r, t = job.t, bx = boxes, ev = events, lt = loot }, droppedEvents + droppedLoot
end
BoxJobs.Sanitize = sanitize

------------------------------------------------------------------ versions, merge

-- A number that grows with every change of a job; peers compare it to find jobs that need sending.
---@param job BoxJob
---@return number
local function version(job)
    local sum = job.t or 0
    for _, event in ipairs(job.ev or {}) do sum = sum + event.t end
    for _, loot in ipairs(job.lt or {}) do sum = sum + loot.t end
    return sum
end
BoxJobs.Version = version

---@param jobID string
---@return BoxJob|nil
function BoxJobs:Get(jobID) return self.db[jobID] end

-- Merges a (possibly remote) job. The fixed part of a job I hold never changes. Returns true when anything changed.
---@param incomingJob any
---@return boolean changed
function BoxJobs:Merge(incomingJob)
    local incoming = sanitize(incomingJob)
    if not incoming then return false end
    local stored = self.db[incoming.id]
    if not stored then
        self.db[incoming.id] = incoming
        return true
    end
    if stored.s ~= incoming.s or stored.r ~= incoming.r then return false end
    local eventsChanged, lootChanged
    stored.ev, eventsChanged = mergeLists(stored.ev, incoming.ev, eventKey, MAXIMUM_EVENTS)
    stored.lt, lootChanged = mergeLists(stored.lt, incoming.lt, lootKey, MAXIMUM_LOOT_ENTRIES)
    return eventsChanged or lootChanged
end

-- Whether `playerName` is the job's sender or rogue.
---@param job any
---@param playerName string|nil
---@return boolean
function BoxJobs.Involves(job, playerName)
    return type(job) == "table" and playerName ~= nil and (job.s == playerName or job.r == playerName)
end

------------------------------------------------------------------ changes

-- A new job: `boxes` = { [itemID] = count } (1..MAXIMUM_BOXES boxes), with its `sent` event; `jobID` the id the mail's
-- tag was made from (default: a new one). nil when invalid or the id is taken.
---@param sender string
---@param rogue string
---@param boxes table<integer, integer>
---@param jobID? string
---@return BoxJob|nil
function BoxJobs:Create(sender, rogue, boxes, jobID)
    local createdAt = self.now()
    if jobID and self.db[jobID] then return nil end
    local job = { id = jobID or (sender .. ":" .. createdAt .. ":" .. math.random(1000, 9999)), s = sender, r = rogue, t = createdAt,
        bx = flatOf(boxes), ev = { { k = "sent", b = sender, t = createdAt } } }
    local clean = sanitize(job)
    if not clean then return nil end
    self.db[clean.id] = clean
    return clean
end

-- A job the rogue starts from an untagged mail with boxes (the sender has no job for it): only the `taken` event.
---@param sender string the mail's sender
---@param rogue string me
---@param boxes table<integer, integer>
---@return BoxJob|nil
function BoxJobs:Adopt(sender, rogue, boxes)
    local createdAt = self.now()
    local job = { id = rogue .. ":" .. createdAt .. ":" .. math.random(1000, 9999), s = sender, r = rogue, t = createdAt,
        bx = flatOf(boxes), ev = { { k = "taken", b = rogue, t = createdAt } } }
    local clean = sanitize(job)
    if not clean then return nil end
    self.db[clean.id] = clean
    return clean
end

-- A time after every entry `who` wrote on the job, so the new entry's key is unique.
---@param job BoxJob
---@param who string
---@param now integer
---@return integer
local function nextTime(job, who, now)
    local entryTime = now
    for _, list in ipairs({ job.ev or {}, job.lt or {} }) do
        for _, entry in ipairs(list) do
            if entry.b == who and entry.t >= entryTime then entryTime = entry.t + 1 end
        end
    end
    return entryTime
end

-- Adds an event by `who`; nil when the job is unknown or `who` may not write that kind.
---@param jobID string
---@param kind string
---@param who string
---@return BoxEvent|nil
function BoxJobs:AddEvent(jobID, kind, who)
    local job = self.db[jobID]
    local author = AUTHOR_OF[kind]
    if not job or not author or job[author] ~= who then return nil end
    local event = { k = kind, b = who, t = nextTime(job, who, self.now()) }
    job.ev = mergeLists(job.ev, { event }, eventKey, MAXIMUM_EVENTS)
    return event
end

-- Logs one box of the job unlocked by the rogue. nil when the job is unknown, `who` is not its rogue, or the job
-- holds no such box.
---@param jobID string
---@param who string
---@param boxItemID integer
---@return BoxLoot|nil
function BoxJobs:RecordUnlock(jobID, who, boxItemID)
    local job = self.db[jobID]
    if not job or job.r ~= who then return nil end
    local entry = { b = who, t = nextTime(job, who, self.now()), x = boxItemID }
    local clean = readLoot({ entry }, job)
    if not clean then return nil end
    job.lt = mergeLists(job.lt, clean, lootKey, MAXIMUM_LOOT_ENTRIES)
    return clean[1]
end

------------------------------------------------------------------ reading a job

---@param job BoxJob
---@param kind string
---@return BoxEvent|nil the newest event of that kind
local function lastEvent(job, kind)
    local found
    for _, event in ipairs(job.ev or {}) do
        if event.k == kind and (not found or event.t >= found.t) then found = event end
    end
    return found
end
BoxJobs.LastEvent = lastEvent

-- boxes in the job and boxes unlocked
---@param job BoxJob
---@return integer total
---@return integer unlocked
function BoxJobs.Counts(job)
    local total, unlocked = 0, 0
    for index = 2, #job.bx, 2 do total = total + job.bx[index] end
    local boxes = itemMap(job.bx)
    local unlockedByItem = {}
    for _, loot in ipairs(job.lt or {}) do
        if (unlockedByItem[loot.x] or 0) < (boxes[loot.x] or 0) then
            unlockedByItem[loot.x] = (unlockedByItem[loot.x] or 0) + 1
            unlocked = unlocked + 1
        end
    end
    return total, unlocked
end

-- the boxes still locked: { [itemID] = count }
---@param job BoxJob
---@return table<integer, integer>
function BoxJobs.Remaining(job)
    local remaining = itemMap(job.bx)
    for _, loot in ipairs(job.lt or {}) do
        if (remaining[loot.x] or 0) > 0 then remaining[loot.x] = remaining[loot.x] - 1 end
    end
    for itemID, count in pairs(remaining) do if count <= 0 then remaining[itemID] = nil end end
    return remaining
end

-- The job's state: a closing event wins (cancel, then done, then returned, then unopened); else how far the
-- unlocking got; else whether the rogue took the mail. Returns the state, the boxes unlocked and the boxes in all.
---@param job BoxJob
---@return BoxJobState state
---@return integer unlocked
---@return integer total
function BoxJobs.State(job)
    local total, unlocked = BoxJobs.Counts(job)
    local state
    if lastEvent(job, "cancel") then state = "cancelled"
    elseif lastEvent(job, "done") then state = "done"
    elseif lastEvent(job, "returned") then state = "returned"
    elseif lastEvent(job, "unopened") then state = "unopened"
    elseif unlocked >= total then state = "unlocked"
    elseif unlocked > 0 then state = "unlocking"
    elseif lastEvent(job, "taken") then state = "taken"
    else state = "sent" end
    return state, unlocked, total
end

---@type table<string, boolean>
local CLOSED = { cancelled = true, done = true }
---@type table<string, boolean>
local WAITING = { sent = true, taken = true, unlocking = true }

---@param job BoxJob
---@return boolean
function BoxJobs.IsClosed(job) return CLOSED[(BoxJobs.State(job))] == true end

-- the time of the job's newest entry (or its creation)
---@param job BoxJob
---@return integer
function BoxJobs.LastActivity(job)
    local newest = job.t
    for _, list in ipairs({ job.ev or {}, job.lt or {} }) do
        for _, entry in ipairs(list) do if entry.t > newest then newest = entry.t end end
    end
    return newest
end

-- Whether the job still waits for boxes to be unlocked (sent, taken, unlocking) and nothing happened on it for `days`.
---@param job BoxJob
---@param now integer
---@param days integer
---@return boolean
function BoxJobs.TimedOut(job, now, days)
    if not WAITING[(BoxJobs.State(job))] or type(days) ~= "number" or days < 1 then return false end
    return now - BoxJobs.LastActivity(job) >= days * SECONDS_PER_DAY
end

-- What the return mail carries: the job's boxes, unlocked or not ({ [itemID] = count }).
---@param job BoxJob
---@return table<integer, integer>
function BoxJobs.ReturnPlan(job) return itemMap(job.bx) end

-- the states in which the job's boxes are in the rogue's bags
---@type table<string, boolean>
local HELD = { taken = true, unlocking = true, unlocked = true, unopened = true }

-- Whether `job` is mine as the rogue, taken, and still has a box of `boxItemID` locked.
---@param job BoxJob
---@param me string
---@param boxItemID integer
---@return boolean
local function waitsForBox(job, me, boxItemID)
    if job.r ~= me or not lastEvent(job, "taken") then return false end
    local state = BoxJobs.State(job)
    return (state == "taken" or state == "unlocking") and (BoxJobs.Remaining(job)[boxItemID] or 0) > 0
end

-- The job one unlocked box of `boxItemID` belongs to: `preferredJobID` (the row the rogue clicked) when it still waits
-- for such a box, else among my jobs the one I took first that does. nil when none.
---@param me string
---@param boxItemID integer
---@param preferredJobID? string
---@return BoxJob|nil
function BoxJobs:MatchBox(me, boxItemID, preferredJobID)
    local preferred = preferredJobID and self.db[preferredJobID]
    if preferred and waitsForBox(preferred, me, boxItemID) then return preferred end
    local best, bestTaken
    for _, job in pairs(self.db) do
        if waitsForBox(job, me, boxItemID) then
            local taken = lastEvent(job, "taken").t
            if not best or taken < bestTaken or (taken == bestTaken and job.id < best.id) then best, bestTaken = job, taken end
        end
    end
    return best
end

-- Brings my jobs as the rogue up to date with the unlocked boxes in my bags (`unlockedCounts` = { [itemID] = count }):
-- each unlocked box beyond those already logged on a job whose boxes I hold is logged on `preferredJobID` (the row
-- whose button cast Pick Lock) or else the job I took first that still waits for one (MatchBox). Boxes unlocked by
-- hand count alike. Returns the jobs that changed.
---@param me string
---@param unlockedCounts table<integer, integer>
---@param preferredJobID? string
---@return BoxJob[]
function BoxJobs:RecordUnlocked(me, unlockedCounts, preferredJobID)
    local logged = {}
    for _, job in pairs(self.db) do
        if job.r == me and HELD[(BoxJobs.State(job))] then
            local locked = BoxJobs.Remaining(job)
            for itemID, count in pairs(itemMap(job.bx)) do
                logged[itemID] = (logged[itemID] or 0) + count - (locked[itemID] or 0)
            end
        end
    end
    local changed, seen = {}, {}
    for itemID, count in pairs(unlockedCounts or {}) do
        for _ = 1, math.min(count - (logged[itemID] or 0), addon.Lockboxes.MAXIMUM_BOXES) do
            local job = self:MatchBox(me, itemID, preferredJobID)
            if not job or not self:RecordUnlock(job.id, me, itemID) then break end
            if not seen[job.id] then seen[job.id] = true; changed[#changed + 1] = job end
        end
    end
    return changed
end

-- The job and mail kind ("box": the boxes to the rogue, "boxret": the return mail) a mail tag stands for; nil when
-- none of my jobs has it.
---@param tag string
---@return BoxJob|nil
---@return "box"|"boxret"|nil
function BoxJobs:FindByTag(tag)
    if type(tag) ~= "string" then return nil, nil end
    for _, job in pairs(self.db) do
        for _, mode in ipairs({ "box", "boxret" }) do
            if addon.MailQueue.Tag(job.id, mode) == tag then return job, mode end
        end
    end
    return nil, nil
end

---@type table<BoxJobState, integer>
local STATE_RANK = { sent = 1, taken = 2, unlocking = 3, unlocked = 4, unopened = 5, returned = 6, done = 7, cancelled = 8 }

-- The jobs `who` takes part in (nil: all), open ones first by state, newest first; closed ones only with `showClosed`.
---@param who string|nil
---@param showClosed boolean|nil
---@return BoxJob[]
function BoxJobs:List(who, showClosed)
    local selected = {}
    for _, job in pairs(self.db) do
        if (who == nil or BoxJobs.Involves(job, who)) and (showClosed or not BoxJobs.IsClosed(job)) then
            selected[#selected + 1] = job
        end
    end
    table.sort(selected, function(left, right)
        local leftRank, rightRank = STATE_RANK[(BoxJobs.State(left))], STATE_RANK[(BoxJobs.State(right))]
        if leftRank ~= rightRank then return leftRank < rightRank end
        if left.t ~= right.t then return left.t > right.t end
        return left.id < right.id
    end)
    return selected
end

------------------------------------------------------------------ unlocking boxes (the rogue's client)

---@class BoxStep
---@field bag integer
---@field slot integer
---@field itemID integer

-- The next box of a job row's unlock button: the first locked lockbox in my bags (Api.BagLockboxes, bag order) of a
-- kind the job `jobID` (mine, taken) still has locked. nil when none.
---@param bagBoxes { bag: integer, slot: integer, itemID: integer, locked: boolean }[]
---@param me string
---@param jobID string
---@return BoxStep|nil
function BoxJobs:NextStep(bagBoxes, me, jobID)
    local job = self.db[jobID]
    if not job then return nil end
    for _, box in ipairs(bagBoxes or {}) do
        if box.locked and waitsForBox(job, me, box.itemID) then return { bag = box.bag, slot = box.slot, itemID = box.itemID } end
    end
    return nil
end

-- How many boxes of the job are still locked.
---@param job BoxJob
---@return integer
function BoxJobs.LockedCount(job)
    local count = 0
    for _, left in pairs(BoxJobs.Remaining(job)) do count = count + left end
    return count
end

------------------------------------------------------------------ the timeout setting (db.ui, this client only)

BoxJobs.TIMEOUT_MODES = { "off", "recommend", "auto" }
BoxJobs.DEFAULT_TIMEOUT_DAYS = 7

-- What to do with jobs whose boxes stay locked: "off" (only the sender's "no progress" flag, the default), "recommend"
-- (a send back row at the rogue's mailbox) or "auto" (the return mail is planned by itself); and after how many
-- days (1..30, default 7).
---@param ui table|nil db.ui
---@return BoxTimeoutMode mode
---@return integer days
function BoxJobs.TimeoutSetting(ui)
    local mode, days = "off", BoxJobs.DEFAULT_TIMEOUT_DAYS
    if type(ui) == "table" then
        for _, known in ipairs(BoxJobs.TIMEOUT_MODES) do if ui.boxTimeoutMode == known then mode = known end end
        days = addon.Utility.SafeInteger(ui.boxTimeoutDays, 1, 30) or days
    end
    return mode, days
end

---@param ui table db.ui
---@param mode BoxTimeoutMode|nil nil keeps it
---@param days integer|nil nil keeps it
function BoxJobs.SetTimeout(ui, mode, days)
    if type(ui) ~= "table" then return end
    for _, known in ipairs(BoxJobs.TIMEOUT_MODES) do if mode == known then ui.boxTimeoutMode = known ~= "off" and known or nil end end
    if days ~= nil then
        local clean = addon.Utility.SafeInteger(days, 1, 30)
        if clean then ui.boxTimeoutDays = clean ~= BoxJobs.DEFAULT_TIMEOUT_DAYS and clean or nil end
    end
end

------------------------------------------------------------------ sync digests

---@param board BoxJobBoard
---@return BoxJob[] newest first
local function newestFirst(board)
    local jobs = {}
    for _, job in pairs(board.db) do jobs[#jobs + 1] = job end
    table.sort(jobs, function(left, right)
        if left.t ~= right.t then return left.t > right.t end
        return left.id < right.id
    end)
    return jobs
end

-- { [jobID] = version } of my newest `limit` jobs (HELLO.bdig), and when more are held, the creation time of the
-- oldest one covered (HELLO.bdigFrom): a peer must not take the absence of an older job for a gap.
---@param limit? integer default DIGEST_SIZE
---@return table<string, number>
---@return integer|nil coveredFrom
function BoxJobs:Digest(limit)
    local jobs = newestFirst(self)
    local count = math.min(limit or BoxJobs.DIGEST_SIZE, #jobs)
    local digest = {}
    for index = 1, count do digest[jobs[index].id] = version(jobs[index]) end
    if #jobs > count and count > 0 then return digest, jobs[count].t end
    return digest, nil
end

-- Jobs I hold that the remote digest lacks or has older (at most `limit`, newest first); jobs older than the digest's
-- range are not compared.
---@param remoteDigest table<string, any>
---@param limit? integer default 20
---@param coveredFrom? integer
---@return BoxJob[]
function BoxJobs:Missing(remoteDigest, limit, coveredFrom)
    local missing = {}
    if type(remoteDigest) ~= "table" then return missing end
    for _, job in ipairs(newestFirst(self)) do
        if not (type(coveredFrom) == "number" and job.t < coveredFrom) then
            local remote = remoteDigest[job.id]
            if remote == nil or (type(remote) == "number" and remote < version(job)) then missing[#missing + 1] = job end
        end
        if #missing >= (limit or 20) then break end
    end
    return missing
end

-- Removes closed jobs whose last entry is older than 30 days and any job older than 90 days.
---@param now integer
---@return integer removedCount
function BoxJobs:Prune(now)
    local removed = 0
    for jobID, job in pairs(self.db) do
        local closedOld = BoxJobs.IsClosed(job) and now - BoxJobs.LastActivity(job) > 30 * SECONDS_PER_DAY
        if closedOld or now - job.t > 90 * SECONDS_PER_DAY then
            self.db[jobID] = nil
            removed = removed + 1
        end
    end
    return removed
end

-- Re-validates db.boxJobs on load (allow-list copy); returns the number of dropped jobs.
---@param savedVariables table
---@return integer droppedCount
function BoxJobs.SanitizePersisted(savedVariables)
    local cleanJobs, dropped = addon.Utility.SanitizeMap(savedVariables.boxJobs, sanitize,
        function(jobID, clean) return clean.id == jobID end)
    savedVariables.boxJobs = cleanJobs
    return dropped
end
