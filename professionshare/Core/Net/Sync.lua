local addonName, addon = ...

-- ProfessionShare's protocol on the LibGuildSync-1.0 record-pull engine in guild-only mode (LibGuildSync/Sync.lua: HELLO
-- revisions, pulls on GUILD with retries, give-up reset, GUILD answer dedup, login replies). This file registers what is
-- ProfessionShare's own. Pure: all I/O goes through `environment`, so it is testable offline.
-- OnMessage returns (status, reason): "ok" | "ignored" | "dropped" | "error", for the network trace (Core/Debug/Trace.lua).
-- Protocol 3: every message goes on GUILD; nothing is whispered, and a WHISPER is rejected by the gate.
-- Messages (every message carries v = addon.PROTOCOL and a string type t). The field names are the WIRE FORMAT and stay:
--   HELLO {rev, login?, odig, odigFrom?, xdig?, mdig?, rdig?, orev?, ver?}  my record versions + digests of my newest
--                               100 orders: odig = versions, xdig = their chat and history, mdig = their mail entries,
--                               rdig = their pickup entries; odigFrom = creation time of the oldest order the digests
--                               cover, sent only when I hold more orders than fit (older orders are not compared)
--   WANT  {names}               "send me your record"; only the sender's own name is honoured
--   SNAP  {char}                a character record (no catalog entries: those travel on request)
--   WANTCAT {ids}               "send me the catalog entries of these recipes" (at most 100 ids)
--   CATALOG {catalog}           catalog entries by recipe id; stored only from a member whose record knows the recipe
--   OPUSH {orders}              orders a member lacks (<= 10 per message); a holder drops from its own scheduled push
--                               every order someone else pushed meanwhile
--   ORDER {order}               one order changed (order may carry a recipe name snapshot)
--   OMSG {id, m}                one chat message on an order, only in the sender's own name; orders carry optional msgs
--                               (chat), ev (history), ml (mails sent for the order) and rcv (tagged mails picked up);
--                               ORDER leaves msgs out
--   WANTO {names}, OFFERS {offers}   a character's offers/dibs record
--   HELLO.arev, WANTA {names}, ACCESS {access}   a character's dungeon keys and raid attunements
--   HELLO.rrev, WANTR {names}, REP {rep}   a character's faction standings
--   HELLO.drev, WANTD {names}, FOUND {found}   where a member found recipes (protocol 3.1, Discovery.lua)
--   HELLO.crev, WANTC {names}, CDS {cds, at}   a character's craft cooldowns; `at` = the sender's server time when it
--                               answered, so the receiver converts the ready times to its own clock
--   HELLO.frev, WANTF {names}, FEEDBACK {feedback}   a character's messages for the developer; only the developer's
--                               client pulls and keeps them (Feedback.IsReader)
--   HELLO.wsp                   "skillLine:spellID,..." the spells that opened my profession windows; diagnosis only,
--                               kept by the developer's client (ProfessionSpells)
--   DROP {item}                 a recipe item dropped into my bags
--   DROPA {item, s, r, to}      a member's answer to the recipe drop of `to`; everyone else ignores it
--   HELLO.qrev, WANTQ {names}, QITEMS {qitems}   a character's counts of quest line items (protocol 3.4, QuestItems.lua)
--   HELLO.lrev, WANTL {names}, LOOTP {lootp}   where a character looted rare or better items (protocol 3.5, ItemSources.lua)
--   HELLO.bdig, bdigFrom?       versions of my newest 50 lockbox jobs (protocol 3.3, BoxJobs.lua), like odig/odigFrom
--   BPUSH {jobs}                lockbox jobs a member lacks (<= 10 per message)
--   BOX {job}                   one lockbox job changed
-- A peer can only author its OWN record (SNAP char.name / OFFERS name must equal the sender). Every player name from the
-- wire is compared and stored in canonical form (Utility.CanonicalName), so differently spelled realms meet on one key.

---@class ProfessionShareSyncEnvironment
---@field send fun(message: table, channel: string, target?: string)
---@field now fun(): integer server time
---@field random fun(): number in [0, 1)
---@field store StoreModule
---@field orders OrderBoard
---@field boxJobs? BoxJobBoard lockbox jobs (protocol 3.3); absent = none sent or kept
---@field onChange fun(kind: "chars"|"offers"|"orders"|"boxes"|"access"|"rep"|"cds"|"qitems"|"lootp"|"feedback")
---@field me string|fun(): string|nil my canonical name, or a function returning it
---@field windowSpells? fun(): string|nil my HELLO.wsp
---@field onWindowSpells? fun(sender: string, decoded: table) a peer's HELLO.wsp, decoded
---@field shares? fun(kindName: string): boolean whether a kind of my data may go out (Privacy.Shares); absent = all
---@field tracks? fun(kindName: string): boolean whether records of a kind are kept up to date here (Privacy.Tracks); absent = all

---@class SyncModule
local Sync = {}
addon.Sync = Sync

local library = LibStub("LibGuildSync-1.0")
local ORDERS_PER_PUSH = 10
local BOX_JOBS_PER_PUSH = 10
local MAXIMUM_PUSH_BYTES = 8000
-- catalog on request: ids per WANTCAT, entries per CATALOG, the same id is asked at most once per CATALOG_ASK_SECONDS
Sync.CATALOG_IDS_PER_REQUEST = 100
Sync.CATALOG_ENTRIES_PER_ANSWER = 40
Sync.CATALOG_ASK_SECONDS = 10 * 60
Sync.MAXIMUM_CATALOG_ENTRIES_RECEIVED = 200
-- entries from a member whose record (as I hold it) does not know the recipe yet wait for that member's next record
Sync.MAXIMUM_WAITING_CATALOG_SENDERS = 40

-- the engine's names, so older callers keep working (Sync.GIVE_UP_RESET_SECONDS, ...)
setmetatable(Sync, { __index = library.Sync })

---@param playerName any
---@return any
local function canonical(playerName) return addon.Utility.CanonicalName(playerName) or playerName end

-- an order with every player name in canonical form (a shallow copy; Orders.Merge validates it)
---@param order any
---@return any
local function canonicalOrder(order)
    if type(order) ~= "table" then return order end
    local copy = {}
    for key, value in pairs(order) do copy[key] = value end
    if type(order.requester) == "string" then copy.requester = canonical(order.requester) end
    if type(order.closedBy) == "string" then copy.closedBy = canonical(order.closedBy) end
    if type(order.claims) == "table" then
        local claims = {}
        for crafter, claim in pairs(order.claims) do claims[type(crafter) == "string" and canonical(crafter) or crafter] = claim end
        copy.claims = claims
    end
    for _, listField in ipairs({ "msgs", "ev", "ml", "rcv" }) do
        if type(order[listField]) == "table" then
            local entries = {}
            for index, entry in ipairs(order[listField]) do
                if type(entry) == "table" and type(entry.b) == "string" then
                    local entryCopy = {}
                    for key, value in pairs(entry) do entryCopy[key] = value end
                    entryCopy.b = canonical(entry.b)
                    if type(entry.r) == "string" then entryCopy.r = canonical(entry.r) end
                    entry = entryCopy
                end
                entries[index] = entry
            end
            copy[listField] = entries
        end
    end
    return copy
end
Sync.CanonicalOrder = canonicalOrder

-- a lockbox job with every player name in canonical form (a shallow copy; BoxJobs.Merge validates it)
---@param job any
---@return any
local function canonicalBoxJob(job)
    if type(job) ~= "table" then return job end
    local copy = {}
    for key, value in pairs(job) do copy[key] = value end
    if type(job.s) == "string" then copy.s = canonical(job.s) end
    if type(job.r) == "string" then copy.r = canonical(job.r) end
    for _, listField in ipairs({ "ev", "lt" }) do
        if type(job[listField]) == "table" then
            local entries = {}
            for index, entry in ipairs(job[listField]) do
                if type(entry) == "table" and type(entry.b) == "string" then
                    local entryCopy = {}
                    for key, value in pairs(entry) do entryCopy[key] = value end
                    entryCopy.b = canonical(entry.b)
                    entry = entryCopy
                end
                entries[index] = entry
            end
            copy[listField] = entries
        end
    end
    return copy
end
Sync.CanonicalBoxJob = canonicalBoxJob

-- Whether my records of `kindName` may be announced and sent (the player's privacy choice).
---@param environment ProfessionShareSyncEnvironment
---@param kindName string
---@return boolean
local function shared(environment, kindName)
    return environment.shares == nil or environment.shares(kindName) == true
end

-- Whether records of `kindName` are kept up to date on this client (the player's tracking switch).
---@param environment ProfessionShareSyncEnvironment
---@param kindName string
---@return boolean
local function tracked(environment, kindName)
    return environment.tracks == nil or environment.tracks(kindName) == true
end

-- the kind of my data each outgoing message carries (Privacy.Shares); a type not listed carries none of mine (HELLO,
-- the pull requests WANT*, WANTCAT) or is decided per order (OPUSH)
local MESSAGE_KIND = { SNAP = "char", CATALOG = "char", OFFERS = "offers", ACCESS = "access", REP = "rep", CDS = "cds",
    QITEMS = "qitems", LOOTP = "lootp", FOUND = "found", FEEDBACK = "feedback", ORDER = "orders", OMSG = "orders", BOX = "orders", DROP = "drops", DROPA = "drops" }
-- pushes that carry many members' records: while my orders are not shared, only the records I take no part in go out
local PUSH_LISTS = { OPUSH = { field = "orders", involves = function(order, me) return addon.Orders.Involves(order, me) end },
    BPUSH = { field = "jobs", involves = function(job, me) return addon.BoxJobs.Involves(job, me) end } }

---@param environment ProfessionShareSyncEnvironment
---@return string|nil
local function myName(environment)
    if type(environment.me) == "function" then return environment.me() end
    return environment.me
end

-- The last check before a message leaves, so a send scheduled before the player stopped sharing is held back too.
-- Returns the message to send, or nil. An OPUSH while my orders are not shared keeps only the orders I take no part
-- in (I still relay the others' orders); none left -> nil.
---@param environment ProfessionShareSyncEnvironment
---@param message table
---@return table|nil
function Sync.PrivacyFilter(environment, message)
    if environment.shares == nil or type(message) ~= "table" then return message end
    local kindName = MESSAGE_KIND[message.t]
    if kindName then return shared(environment, kindName) and message or nil end
    local push = PUSH_LISTS[message.t]
    if push and type(message[push.field]) == "table" and not shared(environment, "orders") then
        local me, kept = myName(environment), {}
        for _, record in ipairs(message[push.field]) do
            if not push.involves(record, me) then kept[#kept + 1] = record end
        end
        if #kept == 0 then return nil end
        if #kept < #message[push.field] then
            local copy = {}
            for key, value in pairs(message) do copy[key] = value end
            copy[push.field] = kept
            return copy
        end
    end
    return message
end

------------------------------------------------------------------ catalog on request

-- the scheduled sends of `messageType` that have not gone out yet
---@param sync table
---@param messageType string
---@return table[] pendingSends
local function scheduled(sync, messageType)
    local found = {}
    for _, pendingSend in ipairs(sync.pending) do
        if not pendingSend.cancelled and pendingSend.message and pendingSend.message.t == messageType then found[#found + 1] = pendingSend end
    end
    return found
end

-- Removes `ids` (a set) from every scheduled WANTCAT; a request left empty is not sent.
---@param sync table
---@param ids table<integer, boolean>
local function dropFromCatalogRequests(sync, ids)
    for _, pendingSend in ipairs(scheduled(sync, "WANTCAT")) do
        local kept = {}
        for _, recipeID in ipairs(pendingSend.message.ids) do
            if not ids[recipeID] then kept[#kept + 1] = recipeID end
        end
        pendingSend.message.ids = kept
        if #kept == 0 then pendingSend.cancelled = true end
    end
end

-- Asks for the catalog entries of a stored record's recipes that I have no entry for, after a random 1-5 s delay and at
-- most once per CATALOG_ASK_SECONDS per id (by anyone). The ids join a request that is still waiting.
---@param sync table
---@param characterRecord CharacterRecord
function Sync.RequestMissingCatalog(sync, characterRecord)
    local store, now = sync.environment.store, sync.environment.now()
    sync.catalogAskedAt = sync.catalogAskedAt or {}
    local missingIDs = {}
    for _, profession in pairs(characterRecord.professions or {}) do
        for recipeID in pairs(profession.recipes or {}) do
            local askedAt = sync.catalogAskedAt[recipeID]
            if not store.GetRecipe(recipeID) and not (askedAt and now - askedAt < Sync.CATALOG_ASK_SECONDS) then
                missingIDs[#missingIDs + 1] = recipeID
            end
        end
    end
    table.sort(missingIDs)
    for _, recipeID in ipairs(missingIDs) do
        sync.catalogAskedAt[recipeID] = now
        local request = scheduled(sync, "WANTCAT")
        local pendingSend = request[#request]
        if not pendingSend or #pendingSend.message.ids >= Sync.CATALOG_IDS_PER_REQUEST then
            sync:_later(1 + sync.environment.random() * 4, { t = "WANTCAT", ids = {} }, "GUILD")
            pendingSend = sync.pending[#sync.pending]
        end
        pendingSend.message.ids[#pendingSend.message.ids + 1] = recipeID
    end
    return #missingIDs
end

-- WANTCAT {ids}: a member asks for catalog entries. The ids count as asked (my own request leaves them out), and the
-- entries of recipes my own record knows join my scheduled CATALOG answer (1-5 s later; dropped when someone else sends
-- them first).
---@param sync table
---@param message table
local function onCatalogRequest(sync, message)
    local environment = sync.environment
    local store, Utility = environment.store, addon.Utility
    if type(message.ids) ~= "table" or #message.ids > Sync.CATALOG_IDS_PER_REQUEST then error("bad ids") end
    local now = environment.now()
    sync.catalogAskedAt = sync.catalogAskedAt or {}
    local askedIDs = {}
    for _, recipeID in ipairs(message.ids) do
        if Utility.SafeInteger(recipeID, 1, 2147483647) then
            askedIDs[recipeID] = true
            sync.catalogAskedAt[recipeID] = now
        end
    end
    dropFromCatalogRequests(sync, askedIDs)
    if not shared(environment, "char") then   -- an answer would tell which recipes I know
        sync:_note("ignored", "catalog: I do not share my data")
        return
    end
    local myRecord = store.GetCharacter(sync:_me())
    local alreadyScheduled = {}
    for _, pendingSend in ipairs(scheduled(sync, "CATALOG")) do
        for recipeID in pairs(pendingSend.message.catalog) do alreadyScheduled[recipeID] = true end
    end
    local answerCount = 0
    for recipeID in pairs(askedIDs) do
        local catalogEntry = store.GetRecipe(recipeID)
        if catalogEntry and not alreadyScheduled[recipeID] and store.Knows(myRecord, recipeID) then
            local answers = scheduled(sync, "CATALOG")
            local pendingSend = answers[#answers]
            if not pendingSend or Utility.Count(pendingSend.message.catalog) >= Sync.CATALOG_ENTRIES_PER_ANSWER then
                sync:_later(1 + environment.random() * 4, { t = "CATALOG", catalog = {} }, "GUILD")
                pendingSend = sync.pending[#sync.pending]
            end
            pendingSend.message.catalog[recipeID] = catalogEntry
            answerCount = answerCount + 1
        end
    end
    sync:_note(answerCount > 0 and "ok" or "ignored", ("%d ids asked, %d answered"):format(Utility.Count(askedIDs), answerCount))
end

-- Stores the entries that waited for `sender`'s record and that this record knows; the rest is forgotten.
---@param sync table
---@param sender string
---@param characterRecord CharacterRecord
local function storeWaitingCatalog(sync, sender, characterRecord)
    local waiting = sync.catalogWaiting and sync.catalogWaiting[sender]
    if not waiting then return end
    sync.catalogWaiting[sender] = nil
    local store, accepted = sync.environment.store, {}
    for recipeID, catalogEntry in pairs(waiting) do
        if store.Knows(characterRecord, recipeID) then accepted[recipeID] = catalogEntry end
    end
    store.PutCatalog(accepted)
end

-- CATALOG {catalog}: entries are stored only for recipes the sender's record (as I hold it) knows, each rebuilt by
-- allow-list copy (Store.PutCatalog); the accepted ids leave my own scheduled answers and requests. A valid entry for a
-- recipe the sender's record does not know (or before I hold that record) waits for the sender's next record.
---@param sync table
---@param message table
---@param sender string
local function onCatalog(sync, message, sender)
    local store = sync.environment.store
    if type(message.catalog) ~= "table" then error("bad catalog") end
    local senderRecord = store.GetCharacter(sender)
    local accepted, acceptedIDs, entryCount, rejectedCount, waitingCount = {}, {}, 0, 0, 0
    sync.catalogWaiting = sync.catalogWaiting or {}
    for recipeID, catalogEntry in pairs(message.catalog) do
        entryCount = entryCount + 1
        if entryCount > Sync.MAXIMUM_CATALOG_ENTRIES_RECEIVED then break end
        local clean = addon.Utility.SafeInteger(recipeID, 1, 2147483647) and store.SanitizeCatalogEntry(catalogEntry)
        if not clean then
            rejectedCount = rejectedCount + 1
        elseif store.Knows(senderRecord, recipeID) then
            accepted[recipeID], acceptedIDs[recipeID] = clean, true
        elseif not store.GetRecipe(recipeID) and (sync.catalogWaiting[sender]
            or addon.Utility.Count(sync.catalogWaiting) < Sync.MAXIMUM_WAITING_CATALOG_SENDERS)
            and addon.Utility.Count(sync.catalogWaiting[sender]) < Sync.MAXIMUM_CATALOG_ENTRIES_RECEIVED then
            sync.catalogWaiting[sender] = sync.catalogWaiting[sender] or {}
            sync.catalogWaiting[sender][recipeID] = clean
            waitingCount = waitingCount + 1
        else
            rejectedCount = rejectedCount + 1
        end
    end
    for _, pendingSend in ipairs(scheduled(sync, "CATALOG")) do
        for recipeID in pairs(acceptedIDs) do pendingSend.message.catalog[recipeID] = nil end
        if next(pendingSend.message.catalog) == nil then pendingSend.cancelled = true end
    end
    dropFromCatalogRequests(sync, acceptedIDs)
    local newIDs = {}
    for recipeID in pairs(accepted) do if not store.GetRecipe(recipeID) then newIDs[#newIDs + 1] = recipeID end end
    store.PutCatalog(accepted)
    local added = 0
    for _, recipeID in ipairs(newIDs) do if store.GetRecipe(recipeID) then added = added + 1 end end
    if added > 0 then sync.environment.onChange("chars") end
    sync:_note(added > 0 and "ok" or "ignored", ("%d new entries, %d wait for the sender's record, %d rejected"):format(added,
        waitingCount, rejectedCount))
end

-- A record check that tells the trace when it skipped entries (values a newer build added, entries over a limit): one
-- note per record, with the count, so a version gap shows in /ps trace and the export report.
---@param label string
---@param sanitize fun(record: any): table|nil, integer
---@return fun(record: any): table|nil
local function notingSkips(label, sanitize)
    return function(record)
        local clean, skippedCount = sanitize(record)
        if clean and (skippedCount or 0) > 0 then
            addon.Trace.System("info", label .. ": skipped entries this build does not read",
                ("%s: %d skipped"):format(tostring(clean.name), skippedCount))
        end
        return clean
    end
end

-- The character record: required in every HELLO (rev 0 = none yet), pulled with WANT, answered with SNAP. Catalog
-- entries of its recipes are asked for separately (WANTCAT) when I have none.
---@param environment ProfessionShareSyncEnvironment
---@return RecordKind
local function characterKind(environment)
    local store = environment.store
    return {
        name = "char", label = "char", changeKind = "chars", helloField = "rev", required = true,
        requestType = "WANT", answerType = "SNAP", recordField = "char",
        noneNote = "asked for my record but I have none (no profession scanned)",
        heldRevision = function(playerName)
            local characterRecord = store.GetCharacter(playerName)
            return characterRecord and characterRecord.rev or 0
        end,
        myRecord = function(myName) return shared(environment, "char") and store.GetCharacter(myName) or nil end,
        answer = function(_, record) return { t = "SNAP", char = record } end,
        sanitize = notingSkips("char", store.SanitizeCharacter),   -- allow-list copy: only validated fields of the record are ever stored
        store = function(sync, characterRecord)
            if not store.PutCharacter(characterRecord) then return false end
            storeWaitingCatalog(sync, characterRecord.name, characterRecord)
            Sync.RequestMissingCatalog(sync, characterRecord)
            return true
        end,
    }
end

-- The offers record (protocol 2.1): optional in HELLO (orev), pulled with WANTO, answered with OFFERS.
---@return RecordKind
---@param environment ProfessionShareSyncEnvironment
local function offersKind(environment)
    local Offers = addon.Offers
    return {
        name = "offers", label = "offers", helloField = "orev", absentNote = "offers: peer has none",
        requestType = "WANTO", answerType = "OFFERS", recordField = "offers",
        noneNote = "asked for my offers but I have none",
        heldRevision = function(playerName)
            local offerRecord = Offers.Get(playerName)
            return offerRecord and offerRecord.rev or 0
        end,
        myRecord = function(myName) return shared(environment, "offers") and Offers.Get(myName) or nil end,
        sanitize = notingSkips("offers", Offers.Sanitize),
        store = function(_, offerRecord)
            local dibs = {}   -- dib keys name other players: stored under their canonical names too
            for offerKey, dib in pairs(offerRecord.dibs) do
                local owner, itemID = Offers.ParseKey(offerKey)
                if owner then dibs[Offers.Key(canonical(owner), itemID)] = dib end
            end
            offerRecord.dibs = dibs
            return Offers.Put(offerRecord)
        end,
    }
end

-- The access record (protocol 2.4): keys and attunements. Registered last, so its pulls queue behind the other records;
-- it changes once or twice in a character's life, so after the first exchange only `arev` travels.
---@return RecordKind
---@param environment ProfessionShareSyncEnvironment
local function accessKind(environment)
    local Access = addon.Access
    return {
        name = "access", label = "access", helloField = "arev", absentNote = "access: peer has none",
        requestType = "WANTA", answerType = "ACCESS", recordField = "access",
        noneNote = "asked for my access record but I have none",
        heldRevision = function(playerName)
            local accessRecord = Access.Get(playerName)
            return accessRecord and accessRecord.rev or 0
        end,
        myRecord = function(myName) return shared(environment, "access") and Access.Get(myName) or nil end,
        sanitize = notingSkips("access", Access.Sanitize),
        store = function(_, accessRecord) return Access.Put(accessRecord) end,
    }
end

-- The quest line items record (protocol 3.4): counts of the items the shipped quest lines ask for. Its own privacy
-- switch is off by default; while it is off, HELLO carries no `qrev` and WANTQ for me stays unanswered.
---@return RecordKind
---@param environment ProfessionShareSyncEnvironment
local function questItemsKind(environment)
    local QuestItems = addon.QuestItems
    return {
        name = "qitems", label = "qitems", helloField = "qrev", absentNote = "qitems: peer has none",
        requestType = "WANTQ", answerType = "QITEMS", recordField = "qitems",
        noneNote = "asked for my quest item record but I have none",
        heldRevision = function(playerName)
            if not tracked(environment, "qitems") then return math.huge end   -- never behind: nothing is asked for
            local record = QuestItems.Get(playerName)
            return record and record.rev or 0
        end,
        myRecord = function(myName) return shared(environment, "qitems") and QuestItems.Get(myName) or nil end,
        sanitize = notingSkips("qitems", QuestItems.Sanitize),
        store = function(_, record) return tracked(environment, "qitems") and QuestItems.Put(record) end,
    }
end

-- The observed drops record (protocol 3.5): where a character looted rare or better items. Its own privacy switch is on
-- by default; while it is off, HELLO carries no `lrev` and WANTL for me stays unanswered.
---@return RecordKind
---@param environment ProfessionShareSyncEnvironment
local function lootKind(environment)
    local ItemSources = addon.ItemSources
    return {
        name = "lootp", label = "lootp", helloField = "lrev", absentNote = "lootp: peer has none",
        requestType = "WANTL", answerType = "LOOTP", recordField = "lootp",
        noneNote = "asked for my loot record but I have none",
        heldRevision = function(playerName)
            if not tracked(environment, "lootp") then return math.huge end   -- never behind: nothing is asked for
            local record = ItemSources.Get(playerName)
            return record and record.rev or 0
        end,
        myRecord = function(myName) return shared(environment, "lootp") and ItemSources.Get(myName) or nil end,
        sanitize = notingSkips("lootp", ItemSources.Sanitize),
        store = function(_, record) return tracked(environment, "lootp") and ItemSources.Put(record) end,
    }
end

-- The reputation record (protocol 2.6): faction standings. A level change is announced at once, progress at most every
-- Reputation.PROGRESS_INTERVAL, so `rrev` changes seldom and the record is pulled only after a change.
---@return RecordKind
---@param environment ProfessionShareSyncEnvironment
local function reputationKind(environment)
    local Reputation = addon.Reputation
    return {
        name = "rep", label = "rep", helloField = "rrev", absentNote = "rep: peer has none",
        requestType = "WANTR", answerType = "REP", recordField = "rep",
        noneNote = "asked for my reputation record but I have none",
        heldRevision = function(playerName)
            local reputationRecord = Reputation.Get(playerName)
            return reputationRecord and reputationRecord.rev or 0
        end,
        myRecord = function(myName) return shared(environment, "rep") and Reputation.Get(myName) or nil end,
        sanitize = notingSkips("rep", Reputation.Sanitize),
        store = function(_, reputationRecord) return Reputation.Put(reputationRecord) end,
    }
end

-- The found record (protocol 3.1): where a member found recipes. Only facts nobody had are in it, so it stays small; the
-- facts the receiver's dataset already holds are dropped when it is stored (Discovery.Put).
---@return RecordKind
---@param environment ProfessionShareSyncEnvironment
local function foundKind(environment)
    local Discovery = addon.Discovery
    return {
        name = "found", label = "found", helloField = "drev", absentNote = "found: peer has none",
        requestType = "WANTD", answerType = "FOUND", recordField = "found",
        noneNote = "asked for my found record but I have none",
        heldRevision = function(playerName)
            local record = Discovery.Get(playerName)
            return record and record.rev or 0
        end,
        myRecord = function(myName) return shared(environment, "found") and Discovery.Get(myName) or nil end,
        sanitize = notingSkips("found", Discovery.Sanitize),
        store = function(_, record) return Discovery.Put(record) end,
    }
end

-- The craft cooldown record (protocol 2.8): ready times in the owner's clock. The answer carries the owner's server time
-- (`at`); the receiver keeps the time left and adds it to its own clock (CraftCooldowns.FromWire).
---@return RecordKind
---@param environment ProfessionShareSyncEnvironment
local function cooldownKind(environment)
    local CraftCooldowns = addon.CraftCooldowns
    return {
        name = "cds", label = "cds", helloField = "crev", absentNote = "cds: peer has none",
        requestType = "WANTC", answerType = "CDS", recordField = "cds",
        noneNote = "asked for my cooldown record but I have none",
        heldRevision = function(playerName)
            local cooldownRecord = CraftCooldowns.Get(playerName)
            return cooldownRecord and cooldownRecord.rev or 0
        end,
        myRecord = function(myName) return shared(environment, "cds") and CraftCooldowns.Get(myName) or nil end,
        sanitize = notingSkips("cds", CraftCooldowns.Sanitize),
        store = function(sync, cooldownRecord, message)
            return CraftCooldowns.Put(CraftCooldowns.FromWire(cooldownRecord, message.at, sync.environment.now()))
        end,
        answer = function(sync, cooldownRecord)
            return { t = "CDS", cds = CraftCooldowns.ToWire(cooldownRecord), at = sync.environment.now() }
        end,
    }
end

-- The feedback record (protocol 2.5): messages for the developer. Only a reader (the developer's client) pulls them:
-- for everyone else every announced revision counts as held, and the answer, which reaches every member on GUILD, is not
-- stored.
---@return RecordKind
---@param environment ProfessionShareSyncEnvironment
local function feedbackKind(environment)
    local Feedback = addon.Feedback
    return {
        name = "feedback", label = "feedback", helloField = "frev",
        requestType = "WANTF", answerType = "FEEDBACK", recordField = "feedback",
        noneNote = "asked for my feedback record but I have none",
        heldRevision = function(playerName)
            if not Feedback.IsReader(addon.Utility.Me()) then return math.huge end
            local feedbackRecord = Feedback.Get(playerName)
            return feedbackRecord and feedbackRecord.rev or 0
        end,
        myRecord = function(myName) return shared(environment, "feedback") and Feedback.Get(myName) or nil end,
        sanitize = notingSkips("feedback", Feedback.Sanitize),
        store = function(sync, feedbackRecord) return Feedback.Put(feedbackRecord, sync:_me()) end,
        -- answering means a reader asked: my messages in this record count as delivered (shown to me only)
        answer = function(_, feedbackRecord)
            Feedback.MarkDelivered(feedbackRecord)
            if addon.Events then addon.Events.Fire("DATA_CHANGED", "feedback") end
            return { t = "FEEDBACK", feedback = feedbackRecord }
        end,
    }
end

-- A rough size of an order on the wire before compression, so an OPUSH with long chats stays well below the codec's size limit.
---@param order Order
---@return integer
local function estimatedBytes(order)
    local bytes = 200 + #(order.note or "") + 40 * #(order.ev or {}) + 160 * (#(order.ml or {}) + #(order.rcv or {}))
    for _ in pairs(order.claims or {}) do bytes = bytes + 40 end
    for _, message in ipairs(order.msgs or {}) do bytes = bytes + 50 + #message.x end
    return bytes
end
Sync.EstimatedOrderBytes = estimatedBytes

-- `orders` cut into OPUSH batches of at most ORDERS_PER_PUSH orders and about MAXIMUM_PUSH_BYTES each
---@param orders Order[]
---@return Order[][]
local function pushBatches(orders)
    local batches, batch, batchBytes = {}, {}, 0
    for _, order in ipairs(orders) do
        local bytes = estimatedBytes(order)
        if #batch > 0 and (#batch >= ORDERS_PER_PUSH or batchBytes + bytes > MAXIMUM_PUSH_BYTES) then
            batches[#batches + 1] = batch
            batch, batchBytes = {}, 0
        end
        batch[#batch + 1] = order
        batchBytes = batchBytes + bytes
    end
    if #batch > 0 then batches[#batches + 1] = batch end
    return batches
end
Sync.PushBatches = pushBatches

-- Whether `received` (an order someone sent) carries everything `mine` has: then my push of `mine` is not needed.
---@param received Order
---@param mine Order
---@return boolean
local function covers(received, mine)
    local Orders = addon.Orders
    return Orders.Version(received) >= Orders.Version(mine) and Orders.ExtraVersion(received) >= Orders.ExtraVersion(mine)
        and Orders.MailVersion(received) >= Orders.MailVersion(mine) and Orders.PickupVersion(received) >= Orders.PickupVersion(mine)
end

-- An order arrived (ORDER or OPUSH from anyone): it leaves every scheduled OPUSH of mine that holds the same order in
-- the same or an older state; a push left empty is not sent. Returns how many orders were removed.
---@param pending table[] the engine's scheduled sends
---@param received any the order as it arrived (unvalidated)
---@return integer removedCount
function Sync.SuppressPushed(pending, received)
    local order = addon.Orders.Sanitize(canonicalOrder(received))
    if not order then return 0 end
    local removedCount = 0
    for _, pendingSend in ipairs(pending) do
        local message = pendingSend.message
        if not pendingSend.cancelled and message and message.t == "OPUSH" then
            local kept = {}
            for _, batchOrder in ipairs(message.orders) do
                if batchOrder.id == order.id and covers(order, batchOrder) then removedCount = removedCount + 1
                else kept[#kept + 1] = batchOrder end
            end
            message.orders = kept
            if #kept == 0 then pendingSend.cancelled = true end
        end
    end
    return removedCount
end

-- the order ids in my scheduled pushes
---@param pending table[]
---@return table<string, Order>
local function scheduledPushes(pending)
    local orders = {}
    for _, pendingSend in ipairs(pending) do
        local message = pendingSend.message
        if not pendingSend.cancelled and message and message.t == "OPUSH" then
            for _, order in ipairs(message.orders) do orders[order.id] = order end
        end
    end
    return orders
end

-- HELLO.odig: the digest of my newest orders (odigFrom: where it starts when it is cut); HELLO.xdig: of their chat and
-- history; HELLO.mdig: of their mail entries; HELLO.rdig: of their pickup entries. A member that lacks some gets them
-- pushed on GUILD (OPUSH, at most 10 orders per message, fewer when they carry long chats) after a random 1-6 s; an
-- order already in one of my scheduled pushes is not added again.
---@param environment ProfessionShareSyncEnvironment
---@return SyncHelloHook
local function ordersHelloHook(environment)
    return {
        build = function(_, message)
            message.odig, message.odigFrom = environment.orders:Digest(100)
            message.xdig = environment.orders:ExtraDigest(100)
            message.mdig = environment.orders:MailDigest(100)
            message.rdig = environment.orders:PickupDigest(100)
        end,
        handle = function(sync, message, sender, notes)
            if type(message.odig) ~= "table" then return end
            local coveredFrom = addon.Utility.SafeInteger(message.odigFrom, 0, sync:_horizon())
            sync.peerOrderDigests = sync.peerOrderDigests or {}
            if sync.peerHellos and sync.peerHellos[sender] then
                sync.peerOrderDigests[sender] = { odig = message.odig, from = coveredFrom }
            end
            local alreadyScheduled = scheduledPushes(sync.pending)
            local missingOrders = {}
            for _, order in ipairs(environment.orders:Missing(message.odig, 40, message.xdig, message.mdig, message.rdig, coveredFrom)) do
                if alreadyScheduled[order.id] ~= order then missingOrders[#missingOrders + 1] = order end
            end
            for _, batch in ipairs(pushBatches(missingOrders)) do
                sync:_later(1 + environment.random() * 5, { t = "OPUSH", orders = batch }, "GUILD")
            end
            if #missingOrders > 0 then notes[#notes + 1] = ("orders: peer lacks %d -> OPUSH"):format(#missingOrders) end
        end,
        -- the member's last digest names an order I lack or hold in an older state
        differs = function(sync, sender)
            local entry = sync.peerOrderDigests and sync.peerOrderDigests[sender]
            if not entry then return false end
            for orderID, version in pairs(entry.odig) do
                if type(orderID) == "string" and type(version) == "number" then
                    local mine = environment.orders:Get(orderID)
                    if not mine or addon.Orders.Version(mine) < version then return true end
                end
            end
            return false
        end,
    }
end

-- HELLO.wsp: which spell opened which of my profession windows (sent like the build tag; never used for decisions).
---@param environment ProfessionShareSyncEnvironment
---@return table
local function windowSpellsHelloHook(environment)
    return {
        build = function(_, message) message.wsp = environment.windowSpells and environment.windowSpells() or nil end,
        handle = function(_, message, sender, notes)
            if message.wsp == nil then return end
            local decoded = addon.ProfessionSpells.Decode(message.wsp)
            if not decoded then notes[#notes + 1] = "window spells: invalid, ignored" return end
            notes[#notes + 1] = "window spells " .. #decoded
            if environment.onWindowSpells then environment.onWindowSpells(sender, decoded) end
        end,
    }
end

-- A lockbox job arrived (BOX or BPUSH from anyone): it leaves every scheduled BPUSH of mine that holds the same job at
-- the same or an older version; a push left empty is not sent. Returns how many jobs were removed.
---@param pending table[]
---@param received any the job as it arrived (unvalidated)
---@return integer removedCount
function Sync.SuppressPushedBoxJobs(pending, received)
    local job = addon.BoxJobs.Sanitize(canonicalBoxJob(received))
    if not job then return 0 end
    local removedCount = 0
    for _, pendingSend in ipairs(pending) do
        local message = pendingSend.message
        if not pendingSend.cancelled and message and message.t == "BPUSH" then
            local kept = {}
            for _, held in ipairs(message.jobs) do
                if held.id == job.id and addon.BoxJobs.Version(job) >= addon.BoxJobs.Version(held) then removedCount = removedCount + 1
                else kept[#kept + 1] = held end
            end
            message.jobs = kept
            if #kept == 0 then pendingSend.cancelled = true end
        end
    end
    return removedCount
end

-- HELLO.bdig: the digest of my newest lockbox jobs (bdigFrom: where it starts when it is cut). A member that lacks some
-- gets them pushed on GUILD (BPUSH, at most 10 jobs per message) after a random 1-6 s; a job already in one of my
-- scheduled pushes is not added again. A peer before 3.3 sends no bdig and is never pushed jobs.
---@param environment ProfessionShareSyncEnvironment
---@return SyncHelloHook
local function boxJobsHelloHook(environment)
    return {
        build = function(_, message)
            if environment.boxJobs then message.bdig, message.bdigFrom = environment.boxJobs:Digest() end
        end,
        handle = function(sync, message, _, notes)
            if not environment.boxJobs or type(message.bdig) ~= "table" then return end
            local coveredFrom = addon.Utility.SafeInteger(message.bdigFrom, 0, sync:_horizon())
            local scheduledJobs = {}
            for _, pendingSend in ipairs(sync.pending) do
                local pushMessage = pendingSend.message
                if not pendingSend.cancelled and pushMessage and pushMessage.t == "BPUSH" then
                    for _, job in ipairs(pushMessage.jobs) do scheduledJobs[job.id] = job end
                end
            end
            local missingJobs = {}
            for _, job in ipairs(environment.boxJobs:Missing(message.bdig, 40, coveredFrom)) do
                if scheduledJobs[job.id] ~= job then missingJobs[#missingJobs + 1] = job end
            end
            for first = 1, #missingJobs, BOX_JOBS_PER_PUSH do
                local batch = {}
                for index = first, math.min(#missingJobs, first + BOX_JOBS_PER_PUSH - 1) do batch[#batch + 1] = missingJobs[index] end
                sync:_later(1 + environment.random() * 5, { t = "BPUSH", jobs = batch }, "GUILD")
            end
            if #missingJobs > 0 then notes[#notes + 1] = ("lockboxes: peer lacks %d -> BPUSH"):format(#missingJobs) end
        end,
    }
end

---@param sync table
---@param message table
local function onBoxJobPush(sync, message)
    local environment = sync.environment
    if not environment.boxJobs then sync:_note("ignored", "no lockbox board") return end
    if type(message.jobs) ~= "table" then error("bad jobs") end
    local changedCount, suppressedCount = 0, 0
    for index, job in ipairs(message.jobs) do
        if index > BOX_JOBS_PER_PUSH then break end
        if environment.boxJobs:Merge(canonicalBoxJob(job)) then changedCount = changedCount + 1 end
        suppressedCount = suppressedCount + Sync.SuppressPushedBoxJobs(sync.pending, job)
    end
    if changedCount > 0 then environment.onChange("boxes") end
    sync:_note(changedCount > 0 and "ok" or "ignored", ("%d of %d lockbox jobs changed%s"):format(changedCount,
        math.min(#message.jobs, BOX_JOBS_PER_PUSH), suppressedCount > 0 and ("; %d left my own push"):format(suppressedCount) or ""))
end

---@param sync table
---@param message table
local function onBoxJob(sync, message)
    local environment = sync.environment
    if not environment.boxJobs then sync:_note("ignored", "no lockbox board") return end
    Sync.SuppressPushedBoxJobs(sync.pending, message.job)
    if environment.boxJobs:Merge(canonicalBoxJob(message.job)) then
        environment.onChange("boxes")
        sync:_note("ok", "merged")
    else
        sync:_note("ignored", addon.BoxJobs.Sanitize(message.job) and "no change" or "invalid job")
    end
end

---@param sync table
---@param message table
local function onOrderPush(sync, message)
    local environment = sync.environment
    if type(message.orders) ~= "table" then error("bad orders") end
    local changed, changedCount, suppressedCount = false, 0, 0
    for index, order in ipairs(message.orders) do
        if index > ORDERS_PER_PUSH then break end
        if environment.orders:Merge(canonicalOrder(order)) then changed = true; changedCount = changedCount + 1 end
        suppressedCount = suppressedCount + Sync.SuppressPushed(sync.pending, order)
    end
    if changed then environment.onChange("orders") end
    sync:_note(changed and "ok" or "ignored", ("%d of %d orders changed%s"):format(changedCount, math.min(#message.orders, ORDERS_PER_PUSH),
        suppressedCount > 0 and ("; %d left my own push"):format(suppressedCount) or ""))
end

---@param sync table
---@param message table
local function onOrder(sync, message)
    Sync.SuppressPushed(sync.pending, message.order)
    if sync.environment.orders:Merge(canonicalOrder(message.order)) then
        sync.environment.onChange("orders")
        sync:_note("ok", "merged")
    else
        sync:_note("ignored", addon.Orders.Sanitize(message.order) and "no change" or "invalid order")
    end
end

-- OMSG {id, m}: one chat message on an order (2.9). Only in the sender's own name; an order this client does not hold
-- yet is ignored (the message comes with the order through OPUSH).
---@param sync table
---@param message table
---@param sender string
local function onOrderMessage(sync, message, sender)
    local chatMessage = message.m
    if type(message.id) ~= "string" or type(chatMessage) ~= "table" then error("bad message") end
    if canonical(chatMessage.b) ~= sender then
        sync:_note("dropped", "chat message in another member's name")
        return
    end
    local canonicalMessage = { b = sender, t = chatMessage.t, x = chatMessage.x }
    if sync.environment.orders:MergeMessage(message.id, canonicalMessage) then
        sync.environment.onChange("orders")
        sync:_note("ok", "chat message")
    else
        sync:_note("ignored", sync.environment.orders:Get(message.id) and "known or invalid" or "unknown order")
    end
end

-- DROP {item}: a member's recipe item just dropped into their bags. The client decides from its own tooltip whether to
-- answer and alert (environment.onRecipeDrop, Core/Game/Drops.lua).
---@param sync table
---@param message table
---@param sender string
local function onRecipeDrop(sync, message, sender)
    local itemID = addon.RecipeDrops.SanitizeDrop(message)
    if not itemID then error("bad item") end
    local onDrop = sync.environment.onRecipeDrop
    if onDrop then onDrop(sender, itemID) end
    sync:_note("ok", "recipe drop " .. itemID)
end

-- DROPA {item, s, r, to}: a member's answer to the recipe drop of `to` (shown in that item's tooltip). It goes on GUILD,
-- so everyone but `to` ignores it.
---@param sync table
---@param message table
---@param sender string
local function onRecipeDropAnswer(sync, message, sender)
    if type(message.to) ~= "string" or #message.to > 64 or not addon.Utility.IsSafeName(message.to) then error("bad to") end
    if canonical(message.to) ~= sync:_me() then sync:_note("ignored", "not for me") return end
    if not addon.RecipeDrops.SanitizeAnswer(message) then error("bad answer") end
    if addon.RecipeDrops.AddAnswer(sender, message, sync.environment.now()) then
        sync.environment.onChange("drops")
        sync:_note("ok", "answer " .. tostring(message.s) .. " " .. tostring(message.r))
    else
        sync:_note("ignored", "not one of my recent drops")
    end
end

-- A Sync engine with ProfessionShare's record kinds, the orders digest and the order messages. The result keeps the names
-- older code and tests use: sync.wanted (character pulls), sync.wantedOffers, sync.pending, sync.statistics.
---@param environment ProfessionShareSyncEnvironment
---@return table sync
function Sync.New(environment)
    environment.protocol = environment.protocol or addon.PROTOCOL
    environment.horizon = environment.horizon or addon.Store.Horizon
    environment.log = environment.log or addon.Log
    environment.trace = environment.trace or addon.Trace
    environment.guildOnly = true
    local send = environment.send
    environment.send = function(message, chatChannel, target)
        local allowed = Sync.PrivacyFilter(environment, message)
        if not allowed then
            if environment.log and environment.log.Debug then
                environment.log.Debug("sync.privacy", "a message of mine was held back (not shared)", { type = message.t })
            end
            return
        end
        return send(allowed, chatChannel, target)
    end
    local sync = library.Sync.New(environment)
    sync.wanted = sync:AddRecordKind(characterKind(environment))
    sync.wantedOffers = sync:AddRecordKind(offersKind(environment))
    sync.wantedAccess = sync:AddRecordKind(accessKind(environment))
    sync.wantedReputation = sync:AddRecordKind(reputationKind(environment))
    sync.wantedCooldowns = sync:AddRecordKind(cooldownKind(environment))
    sync.wantedFeedback = sync:AddRecordKind(feedbackKind(environment))
    sync.wantedFound = sync:AddRecordKind(foundKind(environment))
    sync.wantedQuestItems = sync:AddRecordKind(questItemsKind(environment))
    sync.wantedLoot = sync:AddRecordKind(lootKind(environment))
    sync:AddHelloHook(ordersHelloHook(environment))
    sync:AddHelloHook(windowSpellsHelloHook(environment))
    sync:AddHelloHook(boxJobsHelloHook(environment))
    sync:AddHandler("BPUSH", onBoxJobPush)
    sync:AddHandler("BOX", onBoxJob)
    sync:AddHandler("OPUSH", onOrderPush)
    sync:AddHandler("ORDER", onOrder)
    sync:AddHandler("OMSG", onOrderMessage)
    sync:AddHandler("DROP", onRecipeDrop)
    sync:AddHandler("DROPA", onRecipeDropAnswer)
    sync:AddHandler("WANTCAT", onCatalogRequest)
    sync:AddHandler("CATALOG", onCatalog)
    -- the order without its chat: chat messages go out one by one (BroadcastOrderMessage)
    ---@param order Order
    function sync:BroadcastOrder(order) self:_send({ t = "ORDER", order = addon.Orders.WithoutChat(order) }, "GUILD") end
    ---@param orderID string
    ---@param chatMessage OrderMessage
    function sync:BroadcastOrderMessage(orderID, chatMessage) self:_send({ t = "OMSG", id = orderID, m = chatMessage }, "GUILD") end
    ---@param job BoxJob
    function sync:BroadcastBoxJob(job) self:_send({ t = "BOX", job = job }, "GUILD") end
    ---@param itemID integer
    function sync:BroadcastDrop(itemID) self:_send({ t = "DROP", item = itemID }, "GUILD") end
    ---@param target string the looter
    ---@param itemID integer
    ---@param status "g"|"r"
    ---@param rank integer
    function sync:AnswerDrop(target, itemID, status, rank) self:_send({ t = "DROPA", item = itemID, s = status, r = rank, to = target }, "GUILD") end
    return sync
end
