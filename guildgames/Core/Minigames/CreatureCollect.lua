local addonName, addon = ...

-- Collecting the guild's creature knowledge for the next shipped creature library. The maintainer (Model.IsBuildViewer)
-- asks on GUILD; every client answers with the creatures it knows that the shipped library lacks or knows less of, in
-- parts; the maintainer's client checks and keeps them (db.creatures.collected) for tools/creature_library.lua.
-- Messages (protocol 2.4, additive; older peers drop the types):
--   CREQ {id, lib}                          the request: id = its server time, lib = the asker's shipped data version
--   CLIB {to, id, p, of, loc, e}            an answer part p of `of`: loc = the answering client's language, e = entries
-- Pure: the caller gives names, time and settings; nothing here calls the client.
---@class CreatureCollectModule
local CreatureCollect = {}
addon.CreatureCollect = CreatureCollect

CreatureCollect.REQUEST_TYPE, CreatureCollect.ANSWER_TYPE = "CREQ", "CLIB"
CreatureCollect.ANSWER_COOLDOWN = 600      -- a client answers at most once in this many seconds
CreatureCollect.REQUEST_COOLDOWN = 60      -- the maintainer asks at most once a minute
CreatureCollect.REQUEST_MAXIMUM_AGE = 120  -- a request older than this (by its id) is not answered
CreatureCollect.PART_ENTRIES = 60          -- entries per answer part
CreatureCollect.MAXIMUM_ENTRIES = 3000     -- entries one client sends, and one member's entries kept per collection
CreatureCollect.MAXIMUM_PARTS = 50
CreatureCollect.MAXIMUM_COLLECTED = 20000

local lastAnswerAt = nil   -- runtime: when this client last answered
local lastRequestAt = nil  -- runtime: when this client last asked

-- Forgets the runtime cooldowns (tests).
function CreatureCollect.ResetCooldowns() lastAnswerAt, lastRequestAt = nil, nil end

------------------------------------------------------------------ asking

-- The request message, or nil and why not: "viewer" (only the maintainer asks), "cooldown".
---@param myName string|nil
---@param now integer server time
---@return table|nil message
---@return string|nil reason
function CreatureCollect.Request(myName, now)
    if not addon.Model.IsBuildViewer(myName) then return nil, "viewer" end
    if lastRequestAt and now - lastRequestAt < CreatureCollect.REQUEST_COOLDOWN then return nil, "cooldown" end
    lastRequestAt = now
    local state = CreatureCollect.State()
    state.last = { id = now, members = {}, entries = 0, new = 0 }
    return { t = CreatureCollect.REQUEST_TYPE, id = now, lib = addon.CreatureLibrary.Version() }
end

------------------------------------------------------------------ answering

-- Whether `entry` (a clean library entry) tells something the shipped library does not: an npc it lacks, a wider
-- level range, a look, type, sex, power type or class it has none of, or a name or family in a language it lacks.
---@param entry LibraryCreature
---@return boolean
function CreatureCollect.IsNews(entry)
    local shipped = addon.CreatureLibrary.Get(entry.npc)
    if not shipped then return true end
    if entry.lo < shipped.lo or entry.hi > shipped.hi then return true end
    for _, key in ipairs({ "disp", "ty", "sex", "pw", "cb" }) do
        if entry[key] ~= nil and shipped[key] == nil then return true end
    end
    for _, key in ipairs({ "n", "fam" }) do
        for locale in pairs(entry[key] or {}) do
            if not (shipped[key] and shipped[key][locale]) then return true end
        end
    end
    return false
end

-- Everything this account knows as library entries, by npc id: the learned part and every character's seen list
-- (a seen list's names count as `locale`, the client's language). Clean entries, merged per npc.
---@param savedVariables table the account's db
---@param locale string
---@return table<integer, LibraryCreature>
function CreatureCollect.Known(savedVariables, locale)
    local Library, known = addon.CreatureLibrary, {}
    local function add(raw)
        local entry = Library.Sanitize(raw)
        if not entry then return end
        local held = known[entry.npc]
        if not held then known[entry.npc] = entry return end
        held.lo, held.hi = math.min(held.lo, entry.lo), math.max(held.hi, entry.hi)
        for _, key in ipairs({ "disp", "ty", "sex", "pw", "cb" }) do if held[key] == nil then held[key] = entry[key] end end
        for _, key in ipairs({ "n", "fam" }) do
            for language, text in pairs(entry[key] or {}) do
                held[key] = held[key] or {}
                if held[key][language] == nil then held[key][language] = text end
            end
        end
    end
    local learned = type(savedVariables.creatures) == "table" and type(savedVariables.creatures.learned) == "table"
        and savedVariables.creatures.learned or {}
    for npc, raw in pairs(learned) do
        if type(raw) == "table" then
            add({ npc = npc, lo = raw.lo, hi = raw.hi, cls = raw.cls, disp = raw.disp, ty = raw.ty, sex = raw.sex, pw = raw.pw,
                cb = raw.cb, n = raw.n, fam = raw.fam })
        end
    end
    for _, character in pairs(type(savedVariables.characters) == "table" and savedVariables.characters or {}) do
        local collection = type(character) == "table" and type(character.caught) == "table"
            and type(character.caught.collection) == "table" and character.caught.collection or {}
        for npc, raw in pairs(collection) do
            if type(raw) == "table" then
                local stats = type(raw.st) == "table" and raw.st or {}
                add({ npc = npc, lo = raw.lvl, hi = raw.lvl, cls = raw.cls, disp = raw.disp ~= 0 and raw.disp or nil,
                    ty = stats.type, sex = stats.sex, pw = stats.power, n = { [locale] = raw.n }, fam = { [locale] = stats.family } })
            end
        end
    end
    return known
end

-- The answer parts to `request` from `sender`, or nil and why not: "viewer" (the sender is not the maintainer),
-- "self", "off" (answering is turned off), "stale" (an old or bad request id), "cooldown". An account with no news
-- sends one empty part, so the maintainer sees who answered.
---@param request table
---@param sender string canonical name (server-given)
---@param options { myName: string|nil, now: integer, savedVariables: table, locale: string|nil, allow: boolean }
---@return table[]|nil messages
---@return string|nil reason
function CreatureCollect.Answer(request, sender, options)
    if not addon.Model.IsBuildViewer(sender) then return nil, "viewer" end
    if sender == options.myName then return nil, "self" end
    if not options.allow then return nil, "off" end
    local id = addon.Utility.SafeInteger(type(request) == "table" and request.id, 1, 4000000000)
    if not id or math.abs(options.now - id) > CreatureCollect.REQUEST_MAXIMUM_AGE then return nil, "stale" end
    if lastAnswerAt and options.now - lastAnswerAt < CreatureCollect.ANSWER_COOLDOWN then return nil, "cooldown" end
    lastAnswerAt = options.now
    local locale = addon.CreatureLibrary.LOCALES[options.locale] and options.locale or "enUS"
    local news = {}
    for _, entry in pairs(CreatureCollect.Known(options.savedVariables, locale)) do
        if CreatureCollect.IsNews(entry) then news[#news + 1] = entry end
    end
    table.sort(news, function(left, right) return left.npc < right.npc end)
    local count = math.min(#news, CreatureCollect.MAXIMUM_ENTRIES, CreatureCollect.PART_ENTRIES * CreatureCollect.MAXIMUM_PARTS)
    local total = math.max(1, math.ceil(count / CreatureCollect.PART_ENTRIES))
    local messages = {}
    for part = 1, total do
        local entries = {}
        for index = (part - 1) * CreatureCollect.PART_ENTRIES + 1, math.min(count, part * CreatureCollect.PART_ENTRIES) do
            entries[#entries + 1] = news[index]
        end
        messages[part] = { t = CreatureCollect.ANSWER_TYPE, to = sender, id = id, p = part, of = total, loc = locale, e = entries }
    end
    return messages, nil, count
end

------------------------------------------------------------------ receiving (the maintainer)

-- The collection state (db.creatures: `collected` entries by npc, `last` = the newest request's summary).
---@return { collected: table<integer, table>, last: table|nil }
function CreatureCollect.State()
    local library = addon.CreatureLibrary
    library.Learned()   -- makes db.creatures
    local creatures = addon.Store.db.creatures
    if type(creatures.collected) ~= "table" then creatures.collected = {} end
    return creatures
end

-- Takes one answer part from `sender`: only to me, only for my newest request, each part once per member; every entry
-- checked (CreatureLibrary.Sanitize) and merged into `collected` (`by` = how many members told it). Returns "ok",
-- "ignored" or "dropped" and a reason, and the number of entries new to the collection.
---@param message table
---@param sender string canonical name
---@param myName string|nil
---@return string status
---@return string|nil reason
---@return integer added
function CreatureCollect.Receive(message, sender, myName)
    if type(message) ~= "table" or message.to ~= myName then return "ignored", "not mine", 0 end
    if addon.Store.db.readonly then return "ignored", "readonly", 0 end
    local state = CreatureCollect.State()
    local last = state.last
    if type(last) ~= "table" or message.id ~= last.id then return "ignored", "old request", 0 end
    local SafeInteger = addon.Utility.SafeInteger
    local part, total = SafeInteger(message.p, 1, CreatureCollect.MAXIMUM_PARTS), SafeInteger(message.of, 1, CreatureCollect.MAXIMUM_PARTS)
    if not part or not total or part > total or type(message.e) ~= "table" then return "dropped", "shape", 0 end
    if #message.e > CreatureCollect.PART_ENTRIES then return "dropped", "too many", 0 end
    if type(last.members) ~= "table" then last.members = {} end
    local member = last.members[sender]
    if type(member) ~= "table" then
        if addon.Utility.Count(last.members) >= 1000 then return "dropped", "members", 0 end
        member = { parts = {}, of = total, entries = 0 }
        last.members[sender] = member
    end
    if member.parts[part] then return "ignored", "repeat", 0 end
    member.parts[part] = true
    local locale = addon.CreatureLibrary.LOCALES[message.loc] and message.loc or nil
    local collected, added = state.collected, 0
    for _, raw in ipairs(message.e) do
        local entry = member.entries < CreatureCollect.MAXIMUM_ENTRIES and addon.CreatureLibrary.Sanitize(raw)
        if entry then
            member.entries = member.entries + 1
            local held = collected[entry.npc]
            if not held then
                if addon.Utility.Count(collected) >= CreatureCollect.MAXIMUM_COLLECTED then break end
                local npc = entry.npc
                entry.by, entry.npc = 1, nil
                collected[npc] = entry
                added = added + 1
            else
                held.by = (tonumber(held.by) or 1) + 1
                held.lo, held.hi = math.min(held.lo, entry.lo), math.max(held.hi, entry.hi)
                for _, key in ipairs({ "disp", "ty", "sex", "pw", "cb" }) do if held[key] == nil then held[key] = entry[key] end end
                for _, key in ipairs({ "n", "fam" }) do
                    for language, text in pairs(entry[key] or {}) do
                        held[key] = held[key] or {}
                        if held[key][language] == nil then held[key][language] = text end
                    end
                end
            end
        end
    end
    last.entries = (tonumber(last.entries) or 0) + #message.e
    last.new = (tonumber(last.new) or 0) + added
    if locale then member.loc = locale end
    return "ok", nil, added
end

-- The newest collection in short: when, members who answered (all parts or not), entries and new creatures.
---@return { at: integer, members: integer, complete: integer, entries: integer, new: integer, collected: integer }|nil
function CreatureCollect.Summary()
    local state = CreatureCollect.State()
    local last = state.last
    if type(last) ~= "table" or not last.id then return nil end
    local members, complete = 0, 0
    for _, member in pairs(type(last.members) == "table" and last.members or {}) do
        members = members + 1
        local got = 0
        for _ in pairs(type(member.parts) == "table" and member.parts or {}) do got = got + 1 end
        if got >= (tonumber(member.of) or 1) then complete = complete + 1 end
    end
    return { at = last.id, members = members, complete = complete, entries = tonumber(last.entries) or 0,
        new = tonumber(last.new) or 0, collected = addon.Utility.Count(state.collected) }
end

-- Re-checks the collected part on load: entries checked, `by` kept as a count, the newest summary kept as numbers and
-- member names that are safe. Called by CreatureLibrary.SanitizePersisted with the raw db.creatures.
---@param raw table|nil the stored db.creatures before it is rebuilt
---@return table|nil collected
---@return table|nil last
---@return integer dropped
function CreatureCollect.SanitizeStored(raw)
    if type(raw) ~= "table" then return nil, nil, 0 end
    local collected, dropped = nil, 0
    if type(raw.collected) == "table" then
        collected = {}
        local kept = 0
        for npc, source in pairs(raw.collected) do
            local entry = kept < CreatureCollect.MAXIMUM_COLLECTED and type(source) == "table"
                and addon.Utility.SafeInteger(npc, 1, addon.AzeCaught.MAXIMUM_ID) == npc
                and addon.CreatureLibrary.Sanitize({ npc = npc, lo = source.lo, hi = source.hi, cls = source.cls, disp = source.disp,
                    ty = source.ty, sex = source.sex, pw = source.pw, cb = source.cb, n = source.n, fam = source.fam })
            if entry then
                entry.npc = nil
                entry.by = addon.Utility.SafeInteger(source.by, 1, 100000) or 1
                collected[npc] = entry
                kept = kept + 1
            else
                dropped = dropped + 1
            end
        end
    end
    local last = nil
    if type(raw.last) == "table" and addon.Utility.SafeInteger(raw.last.id, 1, 4000000000) then
        last = { id = raw.last.id, entries = addon.Utility.SafeInteger(raw.last.entries, 0, 1e9) or 0,
            new = addon.Utility.SafeInteger(raw.last.new, 0, 1e9) or 0, members = {} }
        for name, member in pairs(type(raw.last.members) == "table" and raw.last.members or {}) do
            if addon.Utility.IsSafeName(name) and type(member) == "table" then
                local parts = {}
                for part in pairs(type(member.parts) == "table" and member.parts or {}) do
                    if addon.Utility.SafeInteger(part, 1, CreatureCollect.MAXIMUM_PARTS) == part then parts[part] = true end
                end
                last.members[name] = { parts = parts, of = addon.Utility.SafeInteger(member.of, 1, CreatureCollect.MAXIMUM_PARTS) or 1,
                    entries = addon.Utility.SafeInteger(member.entries, 0, 1e6) or 0,
                    loc = addon.CreatureLibrary.LOCALES[member.loc] and member.loc or nil }
            end
        end
    end
    return collected, last, dropped
end
