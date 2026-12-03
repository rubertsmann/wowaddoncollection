local addonName, addon = ...

-- The recipe index: every craftable recipe the game client knows, read from the client itself (Core/Game/RecipeIndexScan.lua
-- walks the recipe ids in the background). This client only, never sent: names are in this client's language. It holds
-- the details (profession, crafted item, reagents, icon); it does NOT say which recipes can be learned on Forever (the
-- client also lists recipes of other game modes): that is what the dataset and the found facts prove (Discovery.lua).
-- Pure Lua. The field names are the saved-data format and stay short.
--   db.recipeIndex = { build, loc, complete, nextID, startedAt, finishedAt, recipes = { [recipeID] = RecipeIndexEntry } }

---@class RecipeIndexEntry
---@field n string name in the index's language
---@field s integer the recipe's skill line (a profession's "Classic" sub line, e.g. 2945)
---@field o? integer crafted item
---@field g? integer[] reagents as itemID, count pairs
---@field i? integer|string icon

---@class RecipeIndexData
---@field build string client build the index was read from
---@field loc string language code of the names
---@field complete boolean
---@field nextID integer first id not read yet
---@field startedAt? integer
---@field finishedAt? integer
---@field recipes table<integer, RecipeIndexEntry>

---@class RecipeIndexModule
local RecipeIndex = {}
addon.RecipeIndex = RecipeIndex

-- the highest recipe id read (a full scan of the client found none above 1306532)
RecipeIndex.MAXIMUM_ID = 1500000
local MAXIMUM_REAGENTS = 12

-- a recipe's skill line -> its profession's skill line (the ids the character records and the profession names use)
RecipeIndex.PROFESSION_OF_SKILL_LINE = {
    [2937] = 171,   -- Alchemy
    [2938] = 164,   -- Blacksmithing
    [2939] = 185,   -- Cooking
    [2940] = 333,   -- Enchanting
    [2941] = 202,   -- Engineering
    [2942] = 129,   -- First Aid
    [2943] = 356,   -- Fishing
    [2944] = 182,   -- Herbalism
    [2945] = 165,   -- Leatherworking
    [2946] = 186,   -- Mining
    [2947] = 393,   -- Skinning
    [2948] = 197,   -- Tailoring
}

---@param skillLineID any
---@return any
function RecipeIndex.Profession(skillLineID)
    return RecipeIndex.PROFESSION_OF_SKILL_LINE[skillLineID] or skillLineID
end

-- version of the index content: lookups built from it (by crafted item, by name) are rebuilt when it changes
RecipeIndex.version = 0

---@return RecipeIndexData|nil
local function data()
    local database = addon.Store and addon.Store.db
    local index = database and database.recipeIndex
    if type(index) ~= "table" or type(index.recipes) ~= "table" then return nil end
    return index
end
RecipeIndex.Data = data

------------------------------------------------------------------ validation (persisted data)

---@param icon any
---@return boolean
local function isValidIcon(icon)
    if type(icon) == "number" then return addon.Utility.SafeInteger(icon, 0, 2147483647) ~= nil end
    return type(icon) == "string" and addon.Utility.CleanString(icon, 200) ~= nil and icon:match("^[%w_%-%. \\/]+$") ~= nil
end

-- A clean copy of one entry, or nil.
---@param entry any
---@return RecipeIndexEntry|nil
function RecipeIndex.SanitizeEntry(entry)
    local Utility = addon.Utility
    if type(entry) ~= "table" then return nil end
    if not Utility.CleanString(entry.n, 120) or entry.n == "" or entry.n:find("|", 1, true) then return nil end
    if not Utility.SafeInteger(entry.s, 1, 1000000) then return nil end
    if entry.o ~= nil and not Utility.SafeInteger(entry.o, 1, 2147483647) then return nil end
    if entry.i ~= nil and not isValidIcon(entry.i) then return nil end
    local reagents
    if entry.g ~= nil then
        if type(entry.g) ~= "table" or #entry.g % 2 ~= 0 or #entry.g > 2 * MAXIMUM_REAGENTS then return nil end
        reagents = {}
        for position, value in ipairs(entry.g) do
            if not Utility.SafeInteger(value, 1, 2147483647) then return nil end
            reagents[position] = value
        end
    end
    if not entry.o and not reagents then return nil end   -- not craftable
    return { n = entry.n, s = entry.s, o = entry.o, g = reagents, i = entry.i }
end

-- Re-validates the persisted index (SavedVariables are untrusted on load). Returns the number of entries dropped.
---@param savedVariables table
---@return integer droppedCount
function RecipeIndex.SanitizePersisted(savedVariables)
    local Utility = addon.Utility
    local index = savedVariables.recipeIndex
    if type(index) ~= "table" then savedVariables.recipeIndex = nil return 0 end
    if not Utility.CleanString(index.build, 40) or not Utility.CleanString(index.loc, 8) then
        savedVariables.recipeIndex = nil
        return 1
    end
    local recipes, droppedCount = Utility.SanitizeMap(index.recipes, RecipeIndex.SanitizeEntry,
        function(recipeID) return Utility.SafeInteger(recipeID, 1, RecipeIndex.MAXIMUM_ID) ~= nil end)
    savedVariables.recipeIndex = { build = index.build, loc = index.loc, complete = index.complete == true,
        nextID = Utility.SafeInteger(index.nextID, 1, RecipeIndex.MAXIMUM_ID + 1) or 1,
        startedAt = Utility.SafeInteger(index.startedAt, 0, 2147483647), finishedAt = Utility.SafeInteger(index.finishedAt, 0, 2147483647),
        recipes = recipes }
    return droppedCount
end

------------------------------------------------------------------ building (Core/Game/RecipeIndexScan.lua)

-- Whether the index must be (re)read for this client build and language.
---@param build string
---@param languageCode string
---@return boolean
function RecipeIndex.NeedsScan(build, languageCode)
    local index = data()
    return not index or index.build ~= build or index.loc ~= languageCode or not index.complete
end

-- Starts or resumes a read: same build and language and not complete -> resume at nextID, else start empty.
---@param build string
---@param languageCode string
---@param now integer
---@return integer nextID
function RecipeIndex.Begin(build, languageCode, now)
    local index = data()
    if index and index.build == build and index.loc == languageCode and not index.complete then return index.nextID end
    addon.Store.db.recipeIndex = { build = build, loc = languageCode, complete = false, nextID = 1, startedAt = now, recipes = {} }
    RecipeIndex.version = RecipeIndex.version + 1
    return 1
end

-- Stores one recipe read from the client (dropped when not craftable or malformed). Returns true when stored.
---@param recipeID integer
---@param entry table
---@return boolean
function RecipeIndex.Put(recipeID, entry)
    local index = data()
    local clean = RecipeIndex.SanitizeEntry(entry)
    if not index or not clean or not addon.Utility.SafeInteger(recipeID, 1, RecipeIndex.MAXIMUM_ID) then return false end
    index.recipes[recipeID] = clean
    RecipeIndex.version = RecipeIndex.version + 1
    return true
end

---@param nextID integer
function RecipeIndex.Advance(nextID)
    local index = data()
    if index then index.nextID = nextID end
end

---@param now integer
function RecipeIndex.Finish(now)
    local index = data()
    if not index then return end
    index.complete, index.finishedAt, index.nextID = true, now, RecipeIndex.MAXIMUM_ID + 1
    RecipeIndex.version = RecipeIndex.version + 1
end

-- Drops the index; the next login (or /ps recipes rescan) reads it again.
function RecipeIndex.Clear()
    if addon.Store and addon.Store.db then addon.Store.db.recipeIndex = nil end
    RecipeIndex.version = RecipeIndex.version + 1
end

------------------------------------------------------------------ lookups

---@param recipeID any
---@return RecipeIndexEntry|nil
function RecipeIndex.Get(recipeID)
    local index = data()
    return index and index.recipes[recipeID] or nil
end

-- every recipe of the index (do not change the entries)
---@return table<integer, RecipeIndexEntry>
function RecipeIndex.All()
    local index = data()
    return index and index.recipes or {}
end

-- The entry in the catalog's shape (name, loc, icon, produces, reagents), for code that shows catalog entries.
---@param recipeID any
---@return CatalogEntry|nil
function RecipeIndex.AsCatalogEntry(recipeID)
    local index = data()
    local entry = index and index.recipes[recipeID]
    if not entry then return nil end
    local reagents = {}
    for position = 1, #(entry.g or {}), 2 do reagents[#reagents + 1] = { itemID = entry.g[position], count = entry.g[position + 1] } end
    return { name = entry.n, loc = index.loc, icon = entry.i, produces = entry.o, reagents = reagents }
end

-- A name folded for comparison: case and accents ignored, and everything but letters and digits removed
-- ("Grünwelpen-Armschienen" and "Grünwelpenarmschienen" give the same key).
---@param text any
---@return string
function RecipeIndex.NameKey(text)
    if type(text) ~= "string" then return "" end
    return (addon.Utility.SearchKey(text):gsub("[%s%p]", ""))
end

local lookupVersion, byNameKey, byCraftedItem = -1, nil, nil
local function buildLookups()
    if lookupVersion == RecipeIndex.version and byNameKey then return end
    byNameKey, byCraftedItem = {}, {}
    for recipeID, entry in pairs(RecipeIndex.All()) do
        local nameKey = RecipeIndex.NameKey(entry.n)
        byNameKey[nameKey] = byNameKey[nameKey] or {}
        table.insert(byNameKey[nameKey], recipeID)
        if entry.o then
            byCraftedItem[entry.o] = byCraftedItem[entry.o] or {}
            table.insert(byCraftedItem[entry.o], recipeID)
        end
    end
    for _, list in pairs(byNameKey) do table.sort(list) end
    for _, list in pairs(byCraftedItem) do table.sort(list) end
    lookupVersion = RecipeIndex.version
end

-- recipe ids whose name folds to the same key as `name`
---@param name any
---@return integer[]
function RecipeIndex.FindByName(name)
    buildLookups()
    return byNameKey[RecipeIndex.NameKey(name)] or {}
end

-- recipe ids that craft `itemID`
---@param itemID any
---@return integer[]
function RecipeIndex.FindByCraftedItem(itemID)
    buildLookups()
    return byCraftedItem[itemID] or {}
end

---@class RecipeIndexStatus
---@field present boolean
---@field complete boolean
---@field build? string
---@field nextID? integer
---@field count integer
---@field byProfession table<integer, integer> profession skill line -> recipes

---@return RecipeIndexStatus
function RecipeIndex.Status()
    local index = data()
    local status = { present = index ~= nil, complete = index and index.complete or false, build = index and index.build,
        nextID = index and index.nextID, count = 0, byProfession = {} }
    for _, entry in pairs(index and index.recipes or {}) do
        status.count = status.count + 1
        local professionID = RecipeIndex.Profession(entry.s)
        status.byProfession[professionID] = (status.byProfession[professionID] or 0) + 1
    end
    return status
end
