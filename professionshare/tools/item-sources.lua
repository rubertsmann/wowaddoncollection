-- Builds Core/Data/ItemSourceDataset.lua, where items come from. Three modes (from the professionshare folder):
--   luajit tools/item-sources.lua --list [SavedVariables files ...]
--       writes tools/questlines/out/items.list.txt: the items and recipe spells the scraper reads ("item <id>" /
--       "spell <id>" lines). Items: quest line items (needed and rewards), recipe items, the products and reagents of
--       every recipe proven on Forever (recipe dataset, found facts, members' recipes), and every item the guild looted
--       (lootp). Spells: those recipes. The saved files add the recipe index, catalog, found facts and loot records.
--   luajit tools/item-sources.lua --classic <the items.sources file scrape.py items wrote into tools/questlines/out>
--       replaces the Classic part of the dataset (d, w, v, q, c and the recipes) with what scrape.py items read; the
--       places folded in from the guild's loot (f) are kept.
--   luajit tools/item-sources.lua <SavedVariables file> [more files ...]
--       folds the guild's loot records (lootp, of every member the saved files hold) into `f`: place keys only, never a
--       character name.
-- Writes the dataset (version + 1) only when something changed. Also loadable as a module by the tests:
-- `dofile("tools/item-sources.lua")` returns the functions without running.

local Tool = {}

Tool.DATASET_PATH = "Core/Data/ItemSourceDataset.lua"
Tool.LIST_PATH = "tools/questlines/out/items.list.txt"
local MAXIMUM_ID = 2147483647
local MAXIMUM_FOLDED_PLACES = 12   -- places kept in `f` per item (the ones seen most)

---@param value any
---@return boolean
local function isId(value) return type(value) == "number" and value >= 1 and value <= MAXIMUM_ID and value == math.floor(value) end

---@param text string
---@param name string
---@return function
local function compile(text, name)
    return assert((loadstring or load)(text, name))
end

-- the dataset table of an ItemSourceDataset.lua text
---@param text string
---@return table
function Tool.ReadDataset(text)
    local addon = {}
    compile(text, "ItemSourceDataset")("ProfessionShare", addon)
    local dataset = addon.ItemSourceDataset or {}
    return { version = dataset.version or 0, items = dataset.items or {}, recipes = dataset.recipes or {} }
end

-- the table a generated Lua data file returns (scrape.py items: `return { items = ..., recipes = ... }`), in a sandbox
---@param text string
---@return table
function Tool.ReadReturned(text)
    local chunk = compile(text, "returned")
    if setfenv then setfenv(chunk, {}) end
    local value = chunk()
    assert(type(value) == "table", "the file does not return a table")
    return value
end

-- the saved tables (ProfessionShareDB, ProfessionShareDevDB) of a SavedVariables file, in a sandbox
---@param text string
---@return table[]
function Tool.ReadSavedVariables(text)
    local environment = {}
    local chunk = compile(text, "SavedVariables")
    if setfenv then setfenv(chunk, environment) end
    chunk()
    local tables = {}
    for _, name in ipairs({ "ProfessionShareDB", "ProfessionShareDevDB" }) do
        if type(environment[name]) == "table" then tables[#tables + 1] = environment[name] end
    end
    return tables
end

-- A place key ItemSources reads (area plus optional creature); "u" and anything else is not folded.
---@param key any
---@return boolean
function Tool.IsPlaceKey(key)
    if type(key) ~= "string" or #key > 40 then return false end
    local area = key:match("^(.-):c%d+$") or key
    return area:match("^i%d+$") ~= nil or area:match("^m%d+:%d+:%d+$") ~= nil
end

------------------------------------------------------------------ --list

---@class ItemSourceListInputs
---@field questLines table|nil QuestLineDataset
---@field recipes table|nil RecipeDataset
---@field saved table[] saved tables

-- The items and spells to scrape, sorted.
---@param inputs ItemSourceListInputs
---@return integer[] itemIDs
---@return integer[] spellIDs
function Tool.List(inputs)
    local items, spells = {}, {}
    local function addItem(itemID) if isId(itemID) then items[itemID] = true end end
    for _, quest in pairs(inputs.questLines and inputs.questLines.quests or {}) do
        for _, need in ipairs(quest.need or {}) do addItem(need[1]) end
        for _, listName in ipairs({ "reward", "choice" }) do
            for _, itemID in ipairs(quest[listName] or {}) do addItem(itemID) end
        end
    end
    local recipeDataset = inputs.recipes or {}
    for recipeID in pairs(recipeDataset.recipes or {}) do if isId(recipeID) then spells[recipeID] = true end end
    for itemID, recipeID in pairs(recipeDataset.items or {}) do
        addItem(itemID)
        if isId(recipeID) then spells[recipeID] = true end
    end
    for _, saved in ipairs(inputs.saved or {}) do
        for _, record in pairs(type(saved.found) == "table" and saved.found or {}) do
            for key in pairs(type(record.f) == "table" and record.f or {}) do
                local recipeText, kind, refText = tostring(key):match("^(%d+):(%a):?(%d*)$")
                if recipeText then spells[tonumber(recipeText)] = true end
                if kind == "i" then addItem(tonumber(refText)) end
            end
        end
        for _, character in pairs(type(saved.chars) == "table" and saved.chars or {}) do
            for _, profession in pairs(type(character.professions) == "table" and character.professions or {}) do
                for recipeID in pairs(type(profession.recipes) == "table" and profession.recipes or {}) do
                    if isId(recipeID) then spells[recipeID] = true end
                end
            end
        end
        for _, record in pairs(type(saved.lootp) == "table" and saved.lootp or {}) do
            for itemID in pairs(type(record.items) == "table" and record.items or {}) do addItem(itemID) end
        end
    end
    -- products and reagents of the proven recipes: the recipe index and the catalog of every saved file
    for _, saved in ipairs(inputs.saved or {}) do
        local index = type(saved.recipeIndex) == "table" and type(saved.recipeIndex.recipes) == "table" and saved.recipeIndex.recipes or {}
        for recipeID, entry in pairs(index) do
            if spells[recipeID] and type(entry) == "table" then
                addItem(entry.o)
                local reagents = type(entry.g) == "table" and entry.g or {}
                for position = 1, #reagents, 2 do addItem(reagents[position]) end
            end
        end
        for recipeID, entry in pairs(type(saved.catalog) == "table" and saved.catalog or {}) do
            if spells[recipeID] and type(entry) == "table" then
                addItem(entry.produces)
                for _, reagent in ipairs(type(entry.reagents) == "table" and entry.reagents or {}) do
                    if type(reagent) == "table" then addItem(reagent.itemID) end
                end
            end
        end
    end
    local itemIDs, spellIDs = {}, {}
    for itemID in pairs(items) do itemIDs[#itemIDs + 1] = itemID end
    for spellID in pairs(spells) do if isId(spellID) then spellIDs[#spellIDs + 1] = spellID end end
    table.sort(itemIDs); table.sort(spellIDs)
    return itemIDs, spellIDs
end

------------------------------------------------------------------ --classic and the fold

---@param list any
---@param width integer entries per tuple (0: plain ids)
---@return table|nil
local function cleanList(list, width)
    if type(list) ~= "table" then return nil end
    local clean = {}
    for _, value in ipairs(list) do
        if width == 0 then
            if isId(value) then clean[#clean + 1] = value end
        elseif type(value) == "table" and isId(value[1]) then
            local tuple = { value[1] }
            for position = 2, width do
                local number = tonumber(value[position]) or 0
                tuple[position] = (number >= 0 and number <= MAXIMUM_ID) and number or 0
            end
            clean[#clean + 1] = tuple
        end
    end
    return #clean > 0 and clean or nil
end

-- Replaces the Classic part of the dataset with a scrape (changed in place); `f` stays. Returns the counts.
---@param dataset table
---@param scraped table { items = { [id] = { d, w, v, q, c } }, recipes = { [id] = { t, i } } }
---@return { items: integer, recipes: integer }
function Tool.ReplaceClassic(dataset, scraped)
    local items = {}
    for itemID, entry in pairs(dataset.items) do
        if entry.f then items[itemID] = { f = entry.f } end
    end
    local itemCount, recipeCount = 0, 0
    for itemID, entry in pairs(type(scraped.items) == "table" and scraped.items or {}) do
        if isId(itemID) and type(entry) == "table" then
            local clean = items[itemID] or {}
            clean.d, clean.v = cleanList(entry.d, 3), cleanList(entry.v, 2)
            clean.q, clean.c = cleanList(entry.q, 0), cleanList(entry.c, 0)
            clean.w = entry.w and 1 or nil
            if next(clean) then items[itemID] = clean; itemCount = itemCount + 1 end
        end
    end
    local recipes = {}
    for spellID, entry in pairs(type(scraped.recipes) == "table" and scraped.recipes or {}) do
        if isId(spellID) and type(entry) == "table" then
            local clean = { t = cleanList(entry.t, 2), i = cleanList(entry.i, 0) }
            if next(clean) then recipes[spellID] = clean; recipeCount = recipeCount + 1 end
        end
    end
    dataset.items, dataset.recipes = items, recipes
    return { items = itemCount, recipes = recipeCount }
end

-- Folds the loot records of saved tables into `f` (changed in place): per item the places seen most, at most
-- MAXIMUM_FOLDED_PLACES, together with the places already there. Returns how many place keys are new.
---@param dataset table
---@param savedTables table[]
---@return integer addedCount
function Tool.Fold(dataset, savedTables)
    local counts = {}
    for _, saved in ipairs(savedTables) do
        for _, record in pairs(type(saved.lootp) == "table" and saved.lootp or {}) do
            for itemID, places in pairs(type(record) == "table" and type(record.items) == "table" and record.items or {}) do
                if isId(itemID) and type(places) == "table" then
                    for key, entry in pairs(places) do
                        local count = type(entry) == "table" and tonumber(entry.n) or nil
                        if Tool.IsPlaceKey(key) and count and count >= 1 then
                            counts[itemID] = counts[itemID] or {}
                            counts[itemID][key] = (counts[itemID][key] or 0) + math.min(count, 9999)
                        end
                    end
                end
            end
        end
    end
    local addedCount = 0
    for itemID, byKey in pairs(counts) do
        local entry = dataset.items[itemID] or {}
        local known = {}
        for _, key in ipairs(entry.f or {}) do known[key] = true end
        local keys = {}
        for key in pairs(byKey) do if not known[key] then keys[#keys + 1] = key end end
        table.sort(keys, function(left, right)
            if byKey[left] ~= byKey[right] then return byKey[left] > byKey[right] end
            return left < right
        end)
        local folded = {}
        for _, key in ipairs(entry.f or {}) do folded[#folded + 1] = key end
        for _, key in ipairs(keys) do
            if #folded >= MAXIMUM_FOLDED_PLACES then break end
            folded[#folded + 1] = key
            addedCount = addedCount + 1
        end
        if #folded > 0 then
            table.sort(folded)
            entry.f = folded
            dataset.items[itemID] = entry
        end
    end
    return addedCount
end

------------------------------------------------------------------ writing

---@param map table
---@return any[]
local function sortedKeys(map)
    local keys = {}
    for key in pairs(map) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

---@param value number
---@return string
local function number(value)
    if value == math.floor(value) then return ("%d"):format(value) end
    return ("%.2f"):format(value):gsub("0+$", ""):gsub("%.$", "")
end

---@param list table
---@return string
local function tuples(list)
    local parts = {}
    for index, tuple in ipairs(list) do
        local values = {}
        for position, value in ipairs(tuple) do values[position] = number(value) end
        parts[index] = "{ " .. table.concat(values, ", ") .. " }"
    end
    return "{ " .. table.concat(parts, ", ") .. " }"
end

---@param list table
---@param quote? boolean
---@return string
local function plain(list, quote)
    local parts = {}
    for index, value in ipairs(list) do parts[index] = quote and ("%q"):format(value) or number(value) end
    return "{ " .. table.concat(parts, ", ") .. " }"
end

-- The header of the generated file: the same text as the shipped file's, so a run only changes the data.
---@param currentText string|nil
---@return string
local function header(currentText)
    local head = currentText and currentText:match("^(.-)addon%.ItemSourceDataset = {")
    return head or "local addonName, addon = ...\n\n"
end

-- The dataset as the text of Core/Data/ItemSourceDataset.lua (sorted, so the same data always gives the same file).
---@param dataset table
---@param currentText? string the file as it is now (its header is kept)
---@return string
function Tool.Write(dataset, currentText)
    local lines = { header(currentText) .. "addon.ItemSourceDataset = {", "    version = " .. number(dataset.version) .. ",",
        "    items = {" }
    for _, itemID in ipairs(sortedKeys(dataset.items)) do
        local entry, fields = dataset.items[itemID], {}
        if entry.d then fields[#fields + 1] = "d = " .. tuples(entry.d) end
        if entry.w then fields[#fields + 1] = "w = 1" end
        if entry.v then fields[#fields + 1] = "v = " .. tuples(entry.v) end
        if entry.q then fields[#fields + 1] = "q = " .. plain(entry.q) end
        if entry.c then fields[#fields + 1] = "c = " .. plain(entry.c) end
        if entry.f then fields[#fields + 1] = "f = " .. plain(entry.f, true) end
        if #fields > 0 then lines[#lines + 1] = ("        [%d] = { %s },"):format(itemID, table.concat(fields, ", ")) end
    end
    lines[#lines + 1] = "    },"
    lines[#lines + 1] = "    recipes = {"
    for _, spellID in ipairs(sortedKeys(dataset.recipes)) do
        local entry, fields = dataset.recipes[spellID], {}
        if entry.t then fields[#fields + 1] = "t = " .. tuples(entry.t) end
        if entry.i then fields[#fields + 1] = "i = " .. plain(entry.i) end
        if #fields > 0 then lines[#lines + 1] = ("        [%d] = { %s },"):format(spellID, table.concat(fields, ", ")) end
    end
    lines[#lines + 1] = "    },"
    lines[#lines + 1] = "}"
    return table.concat(lines, "\n") .. "\n"
end

------------------------------------------------------------------ command line

---@param path string
---@return string|nil
local function readFile(path)
    local file = io.open(path, "rb")
    if not file then return nil end
    local text = file:read("*a")
    file:close()
    return text
end

---@param path string
---@param text string
local function writeFile(path, text)
    local file = assert(io.open(path, "wb"), "cannot write " .. path)
    file:write(text)
    file:close()
end

---@param paths string[]
---@return table[]
local function savedTables(paths)
    local tables = {}
    for _, path in ipairs(paths) do
        local text = assert(readFile(path), "cannot open " .. path)
        for _, saved in ipairs(Tool.ReadSavedVariables(text)) do tables[#tables + 1] = saved end
    end
    return tables
end

-- an addon data file's table (QuestLineDataset, RecipeDataset), loaded like the game does
---@param path string
---@param field string
---@return table|nil
local function addonData(path, field)
    local text = readFile(path)
    if not text then return nil end
    local addon = {}
    compile(text, path)("ProfessionShare", addon)
    return addon[field]
end

---@param arguments string[]
---@return integer exit code
function Tool.Main(arguments)
    local mode = arguments[1]
    if mode == "--list" then
        local itemIDs, spellIDs = Tool.List({ questLines = addonData("Core/Data/QuestLineDataset.lua", "QuestLineDataset"),
            recipes = addonData("Core/Data/RecipeDataset.lua", "RecipeDataset"), saved = savedTables({ select(2, unpack(arguments)) }) })
        local lines = {}
        for _, itemID in ipairs(itemIDs) do lines[#lines + 1] = "item " .. itemID end
        for _, spellID in ipairs(spellIDs) do lines[#lines + 1] = "spell " .. spellID end
        writeFile(Tool.LIST_PATH, table.concat(lines, "\n") .. "\n")
        print(("wrote %s: %d items, %d recipe spells"):format(Tool.LIST_PATH, #itemIDs, #spellIDs))
        return 0
    end
    local currentText = readFile(Tool.DATASET_PATH)
    local dataset = Tool.ReadDataset(assert(currentText, "cannot open " .. Tool.DATASET_PATH))
    local changed
    if mode == "--classic" then
        local text = arguments[2] and readFile(arguments[2])
        if not text then
            print("usage: luajit tools/item-sources.lua --classic tools/questlines/out/items.sources.lua")
            return 1
        end
        local counts = Tool.ReplaceClassic(dataset, Tool.ReadReturned(text))
        print(("Classic data: %d items, %d recipes"):format(counts.items, counts.recipes))
        changed = true
    else
        if #arguments == 0 then
            print("usage: luajit tools/item-sources.lua [--list [SV files] | --classic <file> | <SavedVariables file> ...]")
            return 1
        end
        local addedCount = Tool.Fold(dataset, savedTables(arguments))
        print(("folded %d new loot places"):format(addedCount))
        changed = addedCount > 0
    end
    if not changed then
        print("nothing new: " .. Tool.DATASET_PATH .. " is unchanged")
        return 0
    end
    dataset.version = dataset.version + 1
    local text = Tool.Write(dataset, currentText)
    if text == currentText then return 0 end
    writeFile(Tool.DATASET_PATH, text)
    print(("wrote %s, version %d"):format(Tool.DATASET_PATH, dataset.version))
    return 0
end

if arg and arg[0] and arg[0]:match("item%-sources%.lua$") then os.exit(Tool.Main({ ... })) end
return Tool
