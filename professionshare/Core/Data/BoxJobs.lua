local addonName, addon = ...

-- Lockbox jobs: lockboxes one member mailed to a guild rogue, as a merge-able record like an order (message arrival
-- order never matters). The fixed part (id, sender, rogue, created, boxes) is set by the id; the history (ev) and the
-- loot of each opened box (lt) are lists that merge as unions. Each entry kind has one author: the sender writes
-- sent, done and cancel; the rogue writes taken, unopened, returned and every loot entry. An entry by anyone else is
-- dropped on read. The field names are the wire and saved-data format and stay as they are.
-- Pure: no WoW calls.

---@class BoxEvent
---@field k "sent"|"taken"|"unopened"|"returned"|"done"|"cancel"
---@field b string who
---@field t integer server time

---@class BoxLoot
---@field b string the rogue
---@field t integer server time
---@field x integer the opened box's item id
---@field i? integer[] flat item list { itemID, count, ... }
---@field c? integer copper

---@class BoxJob
---@field id string "Sender-Realm:createdAt:random"
---@field s string sender
---@field r string rogue
---@field t integer created (server time)
---@field bx integer[] flat box list { itemID, count, ... }
---@field ev? BoxEvent[] oldest first
---@field lt? BoxLoot[] oldest first

---@alias BoxJobState "sent"|"taken"|"opening"|"opened"|"unopened"|"returned"|"done"|"cancelled"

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

-- Allow-list copy of the loot list: entries by the rogue, for a box the job holds, with bounded items and copper.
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
    if not Utility.SafeInteger(job.t, 0, addon.Store.Horizon()) then return nil, 0 end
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

-- Logs one opened box by the rogue: what it held (`items` = { [itemID] = count }) and its copper. nil when the job is
-- unknown, `who` is not its rogue, or the job holds no such box.
---@param jobID string
---@param who string
---@param boxItemID integer
---@param items table<integer, integer>|nil
---@param copper integer|nil
---@return BoxLoot|nil
function BoxJobs:RecordLoot(jobID, who, boxItemID, items, copper)
    local job = self.db[jobID]
    if not job or job.r ~= who then return nil end
    local entry = { b = who, t = nextTime(job, who, self.now()), x = boxItemID, i = flatOf(items),
        c = type(copper) == "number" and copper > 0 and math.floor(copper) or nil }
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

-- boxes in the job and boxes opened (logged), each { [itemID] = count }
---@param job BoxJob
---@return integer total
---@return integer opened
function BoxJobs.Counts(job)
    local total, opened = 0, 0
    for index = 2, #job.bx, 2 do total = total + job.bx[index] end
    local boxes = itemMap(job.bx)
    local openedByItem = {}
    for _, loot in ipairs(job.lt or {}) do
        if (openedByItem[loot.x] or 0) < (boxes[loot.x] or 0) then
            openedByItem[loot.x] = (openedByItem[loot.x] or 0) + 1
            opened = opened + 1
        end
    end
    return total, opened
end

-- the boxes not opened yet: { [itemID] = count }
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

-- The job's state: a closing event wins (cancel, then done, then returned, then unopened); else how far the opening
-- got; else whether the rogue took the mail. Returns the state, the boxes opened and the boxes in all.
---@param job BoxJob
---@return BoxJobState state
---@return integer opened
---@return integer total
function BoxJobs.State(job)
    local total, opened = BoxJobs.Counts(job)
    local state
    if lastEvent(job, "cancel") then state = "cancelled"
    elseif lastEvent(job, "done") then state = "done"
    elseif lastEvent(job, "returned") then state = "returned"
    elseif lastEvent(job, "unopened") then state = "unopened"
    elseif opened >= total then state = "opened"
    elseif opened > 0 then state = "opening"
    elseif lastEvent(job, "taken") then state = "taken"
    else state = "sent" end
    return state, opened, total
end

---@type table<string, boolean>
local CLOSED = { cancelled = true, done = true }
---@type table<string, boolean>
local WAITING = { sent = true, taken = true, opening = true }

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

-- Whether the job still waits for boxes to be opened (sent, taken, opening) and nothing happened on it for `days`.
---@param job BoxJob
---@param now integer
---@param days integer
---@return boolean
function BoxJobs.TimedOut(job, now, days)
    if not WAITING[(BoxJobs.State(job))] or type(days) ~= "number" or days < 1 then return false end
    return now - BoxJobs.LastActivity(job) >= days * SECONDS_PER_DAY
end

-- What the return mail carries: the summed loot of the job's entries and, with `withUnopened`, the boxes not opened
-- yet; and the summed copper (an addon cannot attach money: the rogue sends it by hand).
---@param job BoxJob
---@param withUnopened boolean
---@return table<integer, integer> items
---@return integer copper
function BoxJobs.ReturnPlan(job, withUnopened)
    local items, copper = {}, 0
    for _, loot in ipairs(job.lt or {}) do
        for itemID, count in pairs(itemMap(loot.i)) do items[itemID] = (items[itemID] or 0) + count end
        copper = copper + (loot.c or 0)
    end
    if withUnopened then
        for itemID, count in pairs(BoxJobs.Remaining(job)) do items[itemID] = (items[itemID] or 0) + count end
    end
    return items, copper
end

-- The job the loot of one opened box of `boxItemID` belongs to: among my (the rogue's) jobs that I took and still
-- open, the one I took first that has such a box left unopened. nil when none.
---@param me string
---@param boxItemID integer
---@return BoxJob|nil
function BoxJobs:MatchLoot(me, boxItemID)
    local best, bestTaken
    for _, job in pairs(self.db) do
        if job.r == me then
            local state = BoxJobs.State(job)
            local taken = lastEvent(job, "taken")
            if taken and (state == "taken" or state == "opening") and (BoxJobs.Remaining(job)[boxItemID] or 0) > 0 then
                if not best or taken.t < bestTaken or (taken.t == bestTaken and job.id < best.id) then
                    best, bestTaken = job, taken.t
                end
            end
        end
    end
    return best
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
local STATE_RANK = { sent = 1, taken = 2, opening = 3, opened = 4, unopened = 5, returned = 6, done = 7, cancelled = 8 }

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

------------------------------------------------------------------ opening boxes (the rogue's client)

---@class BoxStep
---@field kind "pick"|"open"
---@field bag integer
---@field slot integer
---@field itemID integer

-- The next step of the rogue's opening button: among the lockboxes in my bags (Api.BagLockboxes, bag order) that a
-- job of mine is waiting for (MatchLoot), an unlocked one is opened first, else the first locked one is picked. nil
-- when no box in the bags belongs to a job.
---@param bagBoxes { bag: integer, slot: integer, itemID: integer, locked: boolean }[]
---@param me string
---@return BoxStep|nil
function BoxJobs:NextStep(bagBoxes, me)
    local waiting, firstLocked = {}, nil
    for _, box in ipairs(bagBoxes or {}) do
        if waiting[box.itemID] == nil then waiting[box.itemID] = self:MatchLoot(me, box.itemID) ~= nil end
        if waiting[box.itemID] then
            if not box.locked then return { kind = "open", bag = box.bag, slot = box.slot, itemID = box.itemID } end
            firstLocked = firstLocked or box
        end
    end
    if firstLocked then return { kind = "pick", bag = firstLocked.bag, slot = firstLocked.slot, itemID = firstLocked.itemID } end
    return nil
end

BoxJobs.ARM_SECONDS = 3

-- Whether a loot window is an opened lockbox: a box was used at most ARM_SECONDS before it opened, no loot slot
-- came from a creature or an object, and the bags hold one box of that kind fewer when the window closes.
---@param armed { itemID: integer, at: number, count: integer }|nil the box use (client clock, bag count then)
---@param openedAt number client clock when the loot window opened
---@param fromWorld boolean
---@param countAfter integer the bag count of that box when the window closed
---@return boolean
function BoxJobs.IsBoxLoot(armed, openedAt, fromWorld, countAfter)
    if type(armed) ~= "table" or fromWorld then return false end
    if openedAt < armed.at or openedAt - armed.at > BoxJobs.ARM_SECONDS then return false end
    return countAfter < armed.count
end

------------------------------------------------------------------ the timeout setting (db.ui, this client only)

BoxJobs.TIMEOUT_MODES = { "off", "recommend", "auto" }
BoxJobs.DEFAULT_TIMEOUT_DAYS = 7

-- What to do with jobs whose boxes stay unopened: "off" (only the sender's "no progress" flag), "recommend" (a send
-- back row at the rogue's mailbox, the default) or "auto" (the return mail is planned by itself); and after how many
-- days (1..30, default 7).
---@param ui table|nil db.ui
---@return BoxTimeoutMode mode
---@return integer days
function BoxJobs.TimeoutSetting(ui)
    local mode, days = "recommend", BoxJobs.DEFAULT_TIMEOUT_DAYS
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
    for _, known in ipairs(BoxJobs.TIMEOUT_MODES) do if mode == known then ui.boxTimeoutMode = known ~= "recommend" and known or nil end end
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
