local addonName, addon = ...

-- Recipe discovery: where recipes are found on Forever. Pure Lua: the readers are in Core/Game/Discovery.lua, the shipped
-- knowledge in Core/Data/RecipeDataset.lua, the recipe details in Core/Data/RecipeIndex.lua.
--
-- A fact says "recipe R is found by way K at REF": "R:t:<npcID>" a trainer teaches it, "R:i:<itemID>" a recipe item
-- teaches it, "R:v:<npcID>" a vendor sells its recipe item, "R:g" a member learned it elsewhere (quest, other).
-- Only facts that nobody has yet are recorded: not in the dataset, not in any record held here. Each member keeps one
-- record of what they found (authored ONLY by that member, replaced as a whole by the newer `rev`, like a reputation
-- record) and the guild pulls it (Sync: HELLO.drev, WANTD, FOUND). Facts a newer dataset covers are dropped on load and
-- on receipt, so after an update only new knowledge travels.
-- The field names are the wire and saved-data format and stay short:
--   db.found[playerName] = { name, rev, f = { [factKey] = Fact }, p = { [npcID] = Place } }

---@alias DiscoveryKind "t"|"i"|"v"|"g"

---@class DiscoveryFact
---@field at integer server time found
---@field l? integer skill needed to learn the recipe
---@field m? integer map id where it was found
---@field x? number position on that map in percent
---@field y? number

---@class DiscoveryPlace
---@field m? integer map id where the npc stands
---@field x? number
---@field y? number
---@field n? string npc name as the finder's client showed it
---@field loc? string language code of `n`

---@class DiscoveryRecord
---@field name string the finder, canonical name
---@field rev integer
---@field f table<string, DiscoveryFact>
---@field p table<integer, DiscoveryPlace>

---@class DiscoveryModule
local Discovery = {}
addon.Discovery = Discovery

Discovery.KINDS = { t = "npc", i = "item", v = "npc", g = "none" }
Discovery.MAXIMUM_FACTS = 500
Discovery.MAXIMUM_PLACES = 100
local MAXIMUM_ID = 2147483647

---@return table
local function database() return addon.Store.db end

---@return RecipeDataset
local function dataset() return addon.RecipeDataset or { recipes = {}, items = {}, npcs = {} } end

------------------------------------------------------------------ fact keys

---@param recipeID integer
---@param kind DiscoveryKind
---@param ref? integer
---@return string
function Discovery.Key(recipeID, kind, ref)
    if Discovery.KINDS[kind] == "none" then return recipeID .. ":" .. kind end
    return recipeID .. ":" .. kind .. ":" .. tostring(ref)
end

-- recipeID, kind, ref of a fact key; nil for a malformed key
---@param key any
---@return integer|nil recipeID
---@return DiscoveryKind|nil kind
---@return integer|nil ref
function Discovery.ParseKey(key)
    if type(key) ~= "string" or #key > 40 then return nil end
    local recipeText, kind, refText = key:match("^(%d+):(%a)$")
    if not recipeText then recipeText, kind, refText = key:match("^(%d+):(%a):(%d+)$") end
    local recipeID, ref = tonumber(recipeText), tonumber(refText)
    if not recipeID or recipeID < 1 or recipeID > MAXIMUM_ID or not Discovery.KINDS[kind] then return nil end
    if Discovery.KINDS[kind] == "none" then
        if refText then return nil end
        return recipeID, kind, nil
    end
    if not ref or ref < 1 or ref > MAXIMUM_ID then return nil end
    return recipeID, kind, ref
end

-- the source text the dataset uses for a fact: "t:3365", "i:7451", "g"
---@param kind DiscoveryKind
---@param ref? integer
---@return string
function Discovery.SourceText(kind, ref)
    if Discovery.KINDS[kind] == "none" then return kind end
    return kind .. ":" .. tostring(ref)
end

------------------------------------------------------------------ validation (network and persisted data)

---@param percent any
---@return boolean
local function isPercent(percent) return percent == nil or (addon.Utility.IsFinite(percent) and percent >= 0 and percent <= 100) end

---@param fact any
---@return DiscoveryFact|nil
function Discovery.SanitizeFact(fact)
    local Utility = addon.Utility
    if type(fact) ~= "table" then return nil end
    local foundAt = Utility.SafeInteger(fact.at, 0, addon.Store.Horizon())
    if not foundAt then return nil end
    if fact.l ~= nil and not Utility.SafeInteger(fact.l, 0, 1000) then return nil end
    if fact.m ~= nil and not Utility.SafeInteger(fact.m, 1, 1000000) then return nil end
    if not isPercent(fact.x) or not isPercent(fact.y) then return nil end
    return { at = foundAt, l = fact.l, m = fact.m, x = fact.x, y = fact.y }
end

---@param place any
---@return DiscoveryPlace|nil
function Discovery.SanitizePlace(place)
    local Utility = addon.Utility
    if type(place) ~= "table" then return nil end
    if place.m ~= nil and not Utility.SafeInteger(place.m, 1, 1000000) then return nil end
    if not isPercent(place.x) or not isPercent(place.y) then return nil end
    if place.n ~= nil and not Utility.IsSafeName(place.n) then return nil end
    if place.loc ~= nil and not (type(place.loc) == "string" and place.loc:match("^[%a_]+$") and #place.loc <= 8) then return nil end
    return { m = place.m, x = place.x, y = place.y, n = place.n, loc = place.loc }
end

-- Returns a CLEAN COPY of a found record or nil. Too many facts or places, or a malformed one, reject the record.
---@param record any
---@return DiscoveryRecord|nil
function Discovery.Sanitize(record)
    local Utility = addon.Utility
    if type(record) ~= "table" or not Utility.IsSafeName(record.name) then return nil end
    local revision = Utility.SafeInteger(record.rev, 0, addon.Store.Horizon())
    if not revision or type(record.f) ~= "table" then return nil end
    if record.p ~= nil and type(record.p) ~= "table" then return nil end
    local facts, factCount = {}, 0
    for key, fact in pairs(record.f) do
        factCount = factCount + 1
        if factCount > Discovery.MAXIMUM_FACTS or not Discovery.ParseKey(key) then return nil end
        local cleanFact = Discovery.SanitizeFact(fact)
        if not cleanFact then return nil end
        facts[key] = cleanFact
    end
    local places, placeCount = {}, 0
    for npcID, place in pairs(record.p or {}) do
        placeCount = placeCount + 1
        if placeCount > Discovery.MAXIMUM_PLACES or not Utility.SafeInteger(npcID, 1, MAXIMUM_ID) then return nil end
        local cleanPlace = Discovery.SanitizePlace(place)
        if not cleanPlace then return nil end
        places[npcID] = cleanPlace
    end
    return { name = record.name, rev = revision, f = facts, p = places }
end

------------------------------------------------------------------ what is known

-- Whether the shipped dataset holds this fact (for "g": whether it holds the recipe at all).
---@param recipeID integer
---@param kind DiscoveryKind
---@param ref? integer
---@return boolean
function Discovery.InDataset(recipeID, kind, ref)
    local entry = dataset().recipes[recipeID]
    if not entry then return false end
    if Discovery.KINDS[kind] == "none" then return true end
    local sourceText = Discovery.SourceText(kind, ref)
    for _, source in ipairs(entry.s or {}) do if source == sourceText then return true end end
    return false
end

-- Removes the facts the dataset covers (and the places no fact uses any more). Returns how many facts were removed.
---@param record DiscoveryRecord
---@return integer removedCount
function Discovery.PruneCovered(record)
    local removedCount, usedNpcs = 0, {}
    for key in pairs(record.f) do
        local recipeID, kind, ref = Discovery.ParseKey(key)
        if recipeID and Discovery.InDataset(recipeID, kind, ref) then
            record.f[key] = nil
            removedCount = removedCount + 1
        elseif kind == "t" or kind == "v" then
            usedNpcs[ref] = true
        end
    end
    for npcID in pairs(record.p or {}) do if not usedNpcs[npcID] then record.p[npcID] = nil end end
    return removedCount
end

-- recipe id -> true for every recipe some guild member knows (their character records)
---@param store StoreModule
---@return table<integer, true>
function Discovery.KnownByMembers(store)
    local known = {}
    for _, characterRecord in pairs(store.db.chars) do
        for _, profession in pairs(characterRecord.professions or {}) do
            for recipeID in pairs(profession.recipes or {}) do known[recipeID] = true end
        end
    end
    return known
end

-- recipe id -> true for every recipe proven to exist on Forever: in the dataset, in a found fact, or known by a member
---@param store StoreModule
---@return table<integer, true>
function Discovery.ProvenRecipes(store)
    local proven = Discovery.KnownByMembers(store)
    for recipeID in pairs(dataset().recipes) do proven[recipeID] = true end
    for _, record in pairs(database().found) do
        for key in pairs(record.f) do
            local recipeID = Discovery.ParseKey(key)
            if recipeID then proven[recipeID] = true end
        end
    end
    return proven
end

-- Whether a fact is already known: in the dataset or in any record held here. A "g" fact is known as soon as the recipe
-- is proven in any way (it adds nothing then).
---@param store StoreModule
---@param recipeID integer
---@param kind DiscoveryKind
---@param ref? integer
---@param proven? table<integer, true> a ProvenRecipes result to reuse
---@return boolean
function Discovery.IsKnown(store, recipeID, kind, ref, proven)
    if Discovery.KINDS[kind] == "none" then
        return (proven or Discovery.ProvenRecipes(store))[recipeID] == true
    end
    if Discovery.InDataset(recipeID, kind, ref) then return true end
    local key = Discovery.Key(recipeID, kind, ref)
    for _, record in pairs(database().found) do if record.f[key] then return true end end
    return false
end

------------------------------------------------------------------ store access

---@param playerName string
---@return DiscoveryRecord|nil
function Discovery.Get(playerName) return database().found[playerName] end

-- Stores the record only if it is newer than what we hold; facts the dataset covers are left out. Returns true when stored.
---@param record DiscoveryRecord
---@return boolean
function Discovery.Put(record)
    if type(record) ~= "table" or type(record.name) ~= "string" then return false end
    local storedRecord = database().found[record.name]
    if storedRecord and (storedRecord.rev or 0) >= (record.rev or 0) then return false end
    record.p = record.p or {}
    Discovery.PruneCovered(record)
    database().found[record.name] = record
    return true
end

-- Re-validates persisted records and drops what the dataset now covers. Returns the number of records dropped.
---@param savedVariables table
---@return integer droppedCount
function Discovery.SanitizePersisted(savedVariables)
    local records, droppedCount = addon.Utility.SanitizeMap(savedVariables.found, Discovery.Sanitize,
        function(playerName, clean) return clean.name == playerName end)
    for _, record in pairs(records) do Discovery.PruneCovered(record) end
    savedVariables.found = records
    return droppedCount
end

---@class DiscoveryFactInput
---@field recipeID integer
---@field kind DiscoveryKind
---@field ref? integer
---@field l? integer
---@field m? integer
---@field x? number
---@field y? number

-- Adds the facts nobody has yet to my record (`places`: npc id -> Place for the npcs of new t/v facts). The record keeps
-- the newest MAXIMUM_FACTS facts. Returns how many facts were added (the revision changes only when it is more than 0).
---@param store StoreModule
---@param myName string
---@param facts DiscoveryFactInput[]
---@param places? table<integer, DiscoveryPlace>
---@param now integer
---@return integer addedCount
function Discovery.Record(store, myName, facts, places, now)
    if type(myName) ~= "string" or type(facts) ~= "table" then return 0 end
    local record = database().found[myName] or { name = myName, rev = 0, f = {}, p = {} }
    local proven, addedCount = nil, 0
    for _, input in ipairs(facts) do
        local recipeID, kind, ref = input.recipeID, input.kind, input.ref
        local key = Discovery.KINDS[kind] and addon.Utility.SafeInteger(recipeID, 1, MAXIMUM_ID) and Discovery.Key(recipeID, kind, ref)
        if key and Discovery.ParseKey(key) and not record.f[key] then
            if kind == "g" then proven = proven or Discovery.ProvenRecipes(store) end
            if not Discovery.IsKnown(store, recipeID, kind, ref, proven) then
                local fact = Discovery.SanitizeFact({ at = now, l = input.l, m = input.m, x = input.x, y = input.y })
                if fact then
                    record.f[key] = fact
                    addedCount = addedCount + 1
                    if (kind == "t" or kind == "v") and places and places[ref] and not record.p[ref] then
                        record.p[ref] = Discovery.SanitizePlace(places[ref])
                    end
                end
            end
        end
    end
    if addedCount == 0 then return 0 end
    local keys = {}
    for key in pairs(record.f) do keys[#keys + 1] = key end
    if #keys > Discovery.MAXIMUM_FACTS then
        table.sort(keys, function(left, right)
            if record.f[left].at ~= record.f[right].at then return record.f[left].at < record.f[right].at end
            return left < right
        end)
        for position = 1, #keys - Discovery.MAXIMUM_FACTS do record.f[keys[position]] = nil end
        Discovery.PruneCovered(record)   -- also drops the places of removed facts
    end
    record.rev = math.max(now, (record.rev or 0) + 1)
    database().found[myName] = record
    return addedCount
end

---@return integer recordCount
---@return integer factCount
function Discovery.Counts()
    local factCount = 0
    for _, record in pairs(database().found) do factCount = factCount + addon.Utility.Count(record.f) end
    return addon.Utility.Count(database().found), factCount
end

------------------------------------------------------------------ sources and history (for the views)

---@class DiscoverySource
---@field kind DiscoveryKind|"k"
---@field ref? integer
---@field l? integer
---@field at? integer
---@field finder? string
---@field place? DiscoveryPlace
---@field fromDataset? boolean
---@field names? string[] for "k": the members who know it

-- where the npc stands and its name for the viewer: a finder's place, else the dataset's
---@param npcID integer
---@param place? DiscoveryPlace
---@return DiscoveryPlace|nil
function Discovery.Place(npcID, place)
    if place then return place end
    local npc = dataset().npcs[npcID]
    if not npc then return nil end
    local languageCode = addon.Locale and addon.Locale.clientCode
    local name, nameLanguage = npc.names and npc.names[languageCode], languageCode
    if not name then
        for otherLanguage, otherName in pairs(npc.names or {}) do name, nameLanguage = otherName, otherLanguage break end
    end
    return { m = npc.m, x = npc.x, y = npc.y, n = name, loc = name and nameLanguage or nil }
end

-- Every known way to get a recipe: the dataset's sources, the found facts (with finder and time) and the members who
-- know it. Sorted: trainers, vendors, items, learned elsewhere, known by.
---@param store StoreModule
---@param recipeID integer
---@return DiscoverySource[]
function Discovery.Sources(store, recipeID)
    local sources, seen = {}, {}
    local entry = dataset().recipes[recipeID]
    for _, sourceText in ipairs(entry and entry.s or {}) do
        local kind, refText = sourceText:match("^(%a):?(%d*)$")
        local ref = tonumber(refText)
        if kind and kind ~= "k" and not seen[sourceText] then
            seen[sourceText] = true
            sources[#sources + 1] = { kind = kind, ref = ref, l = entry.l, fromDataset = true,
                place = (kind == "t" or kind == "v") and ref and Discovery.Place(ref) or nil }
        end
    end
    for finder, record in pairs(database().found) do
        for key, fact in pairs(record.f) do
            local factRecipeID, kind, ref = Discovery.ParseKey(key)
            local sourceText = factRecipeID == recipeID and Discovery.SourceText(kind, ref)
            if sourceText and not seen[sourceText] then
                seen[sourceText] = true
                local place = (kind == "t" or kind == "v") and Discovery.Place(ref, record.p[ref])
                    or (fact.m and { m = fact.m, x = fact.x, y = fact.y }) or nil
                sources[#sources + 1] = { kind = kind, ref = ref, l = fact.l, at = fact.at, finder = finder, place = place }
            end
        end
    end
    local knownBy = {}
    for playerName, characterRecord in pairs(store.db.chars) do
        for _, profession in pairs(characterRecord.professions or {}) do
            if profession.recipes and profession.recipes[recipeID] then knownBy[#knownBy + 1] = playerName break end
        end
    end
    if #knownBy > 0 then
        table.sort(knownBy)
        sources[#sources + 1] = { kind = "k", names = knownBy }
    end
    local ORDER = { t = 1, v = 2, i = 3, g = 4, k = 5 }
    table.sort(sources, function(left, right)
        if ORDER[left.kind] ~= ORDER[right.kind] then return ORDER[left.kind] < ORDER[right.kind] end
        return (left.ref or 0) < (right.ref or 0)
    end)
    return sources
end

-- recipe id -> the lowest skill to learn it that the dataset or a found fact names
---@return table<integer, integer>
function Discovery.SkillMap()
    local skills = {}
    local function note(recipeID, skill)
        if skill and (not skills[recipeID] or skill < skills[recipeID]) then skills[recipeID] = skill end
    end
    for recipeID, entry in pairs(dataset().recipes) do note(recipeID, entry.l) end
    for _, record in pairs(database().found) do
        for key, fact in pairs(record.f) do
            local recipeID = Discovery.ParseKey(key)
            if recipeID then note(recipeID, fact.l) end
        end
    end
    return skills
end

---@class DiscoveryComparisonRow
---@field profession integer|string profession skill line ("?" when this client's index does not hold the recipe)
---@field index integer recipes in this client's index
---@field dataset integer recipes the shipped dataset proves
---@field found integer recipes the found facts prove
---@field known integer recipes a member knows
---@field proven integer recipes proven any way
---@field notLearned integer proven, and no member knows it
---@field unproven integer in the index, proven no way (not found yet, or not on Forever)
---@field newInFound integer[] proven by found facts only (not in the dataset): what the next dataset gains

-- The data sources side by side, per profession (the dev view: /psd discovery). Recipe id lists are sorted.
---@param store StoreModule
---@return DiscoveryComparisonRow[] rows by profession, then a "total" row last
function Discovery.Compare(store)
    local RecipeIndex = addon.RecipeIndex
    local known, inDataset, inFound = Discovery.KnownByMembers(store), {}, {}
    for recipeID in pairs(dataset().recipes) do inDataset[recipeID] = true end
    for _, record in pairs(database().found) do
        for key in pairs(record.f) do
            local recipeID = Discovery.ParseKey(key)
            if recipeID then inFound[recipeID] = true end
        end
    end
    local all = {}
    for recipeID in pairs(RecipeIndex.All()) do all[recipeID] = true end
    for _, set in ipairs({ known, inDataset, inFound }) do for recipeID in pairs(set) do all[recipeID] = true end end
    local rowsByProfession, total = {}, nil
    local function newRow(profession)
        return { profession = profession, index = 0, dataset = 0, found = 0, known = 0, proven = 0, notLearned = 0, unproven = 0, newInFound = {} }
    end
    total = newRow("total")
    for recipeID in pairs(all) do
        local entry = RecipeIndex.Get(recipeID)
        local profession = entry and RecipeIndex.Profession(entry.s) or "?"
        local row = rowsByProfession[profession] or newRow(profession)
        rowsByProfession[profession] = row
        local proven = inDataset[recipeID] or inFound[recipeID] or known[recipeID]
        for _, target in ipairs({ row, total }) do
            if entry then target.index = target.index + 1 end
            if inDataset[recipeID] then target.dataset = target.dataset + 1 end
            if inFound[recipeID] then target.found = target.found + 1 end
            if known[recipeID] then target.known = target.known + 1 end
            if proven then target.proven = target.proven + 1 else target.unproven = target.unproven + 1 end
            if proven and not known[recipeID] then target.notLearned = target.notLearned + 1 end
            if inFound[recipeID] and not inDataset[recipeID] then target.newInFound[#target.newInFound + 1] = recipeID end
        end
    end
    local rows = {}
    for _, row in pairs(rowsByProfession) do rows[#rows + 1] = row end
    table.sort(rows, function(left, right) return tostring(left.profession) < tostring(right.profession) end)
    rows[#rows + 1] = total
    for _, row in ipairs(rows) do table.sort(row.newInFound) end
    return rows
end

-- the lowest skill to learn any source names, or nil
---@param sources DiscoverySource[]
---@return integer|nil
function Discovery.SkillToLearn(sources)
    local lowest
    for _, source in ipairs(sources) do
        if source.l and (not lowest or source.l < lowest) then lowest = source.l end
    end
    return lowest
end

---@class DiscoveryHistoryRow
---@field key string
---@field recipeID integer
---@field kind DiscoveryKind
---@field ref? integer
---@field finder string
---@field at integer
---@field l? integer
---@field place? DiscoveryPlace

-- One row per found fact over every record, newest first.
---@return DiscoveryHistoryRow[]
function Discovery.History()
    local rows = {}
    for finder, record in pairs(database().found) do
        for key, fact in pairs(record.f) do
            local recipeID, kind, ref = Discovery.ParseKey(key)
            if recipeID then
                local place = (kind == "t" or kind == "v") and Discovery.Place(ref, record.p[ref])
                    or (fact.m and { m = fact.m, x = fact.x, y = fact.y }) or nil
                rows[#rows + 1] = { key = key, recipeID = recipeID, kind = kind, ref = ref, finder = finder, at = fact.at,
                    l = fact.l, place = place }
            end
        end
    end
    table.sort(rows, function(left, right)
        if left.at ~= right.at then return left.at > right.at end
        if left.finder ~= right.finder then return left.finder < right.finder end
        return left.key < right.key
    end)
    return rows
end

------------------------------------------------------------------ recipe item -> recipe

-- The recipe a recipe item teaches. The client does not link them (the item's spell is a generic "learn" spell), so:
-- the dataset's item list; else the item name after its prefix ("Muster: X") against the recipe names of the index;
-- else that name against the names of the items the recipes craft. Several candidates: the profession from the item's
-- "Requires <profession> (n)" line decides; still several or none: nil (no guess).
---@param itemID integer
---@param itemName string|nil
---@param professionID integer|nil the profession skill line the item requires
---@param itemNameOf fun(itemID: integer): string|nil
---@return integer|nil recipeID
---@return string how "dataset", "name", "crafted item" or why not: "no name", "none", "ambiguous"
function Discovery.MatchRecipeItem(itemID, itemName, professionID, itemNameOf)
    local known = dataset().items[itemID]
    if known then return known, "dataset" end
    if type(itemName) ~= "string" or itemName == "" then return nil, "no name" end
    local RecipeIndex = addon.RecipeIndex
    local baseName = itemName:match("^[^:]+:%s*(.+)$") or itemName
    local function pick(candidates)
        if #candidates == 1 then return candidates[1] end
        if #candidates == 0 or not professionID then return nil end
        local matching = {}
        for _, recipeID in ipairs(candidates) do
            local entry = RecipeIndex.Get(recipeID)
            if entry and RecipeIndex.Profession(entry.s) == professionID then matching[#matching + 1] = recipeID end
        end
        return #matching == 1 and matching[1] or nil
    end
    local byName = RecipeIndex.FindByName(baseName)
    if #byName > 0 then
        local recipeID = pick(byName)
        return recipeID, recipeID and "name" or "ambiguous"
    end
    local baseKey, byItem = RecipeIndex.NameKey(baseName), {}
    for recipeID, entry in pairs(RecipeIndex.All()) do
        if entry.o and RecipeIndex.NameKey(itemNameOf(entry.o)) == baseKey then byItem[#byItem + 1] = recipeID end
    end
    table.sort(byItem)
    if #byItem == 0 then return nil, "none" end
    local recipeID = pick(byItem)
    return recipeID, recipeID and "crafted item" or "ambiguous"
end
