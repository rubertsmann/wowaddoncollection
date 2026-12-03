-- Builds Core/Data/RecipeDataset.lua from saved data: the current dataset plus the found records and the recipes members
-- know, read from one or more SavedVariables files (ProfessionShare.lua or ProfessionShare-Dev.lua of any account).
--   luajit tools/recipe-dataset.lua <SavedVariables file> [more files ...]       (from the professionshare folder)
-- Writes Core/Data/RecipeDataset.lua (version + 1) and prints what it added. Ids and numbers only, plus npc names per
-- client language; character names never go into the dataset (a "known by a member" source is the plain "k").
-- Also loadable as a module by the tests: `dofile("tools/recipe-dataset.lua")` returns the functions without running.

local Tool = {}

local DATASET_PATH = "Core/Data/RecipeDataset.lua"

-- the dataset table of a RecipeDataset.lua text
---@param text string
---@return table
function Tool.ReadDataset(text)
    local addon = {}
    local chunk = assert((loadstring or load)(text, "RecipeDataset"))
    chunk("ProfessionShare", addon)
    local dataset = addon.RecipeDataset or {}
    return { version = dataset.version or 0, recipes = dataset.recipes or {}, items = dataset.items or {}, npcs = dataset.npcs or {} }
end

-- the saved tables (ProfessionShareDB, ProfessionShareDevDB) of a SavedVariables file, in a sandbox
---@param text string
---@return table[]
function Tool.ReadSavedVariables(text)
    local environment = {}
    local chunk = assert((loadstring or load)(text, "SavedVariables"))
    if setfenv then setfenv(chunk, environment) end
    chunk()
    local tables = {}
    for _, name in ipairs({ "ProfessionShareDB", "ProfessionShareDevDB" }) do
        if type(environment[name]) == "table" then tables[#tables + 1] = environment[name] end
    end
    return tables
end

---@param value any
---@return boolean
local function isId(value) return type(value) == "number" and value >= 1 and value <= 2147483647 and value == math.floor(value) end

---@param value any
---@return boolean
local function isPercent(value) return type(value) == "number" and value >= 0 and value <= 100 end

-- Merges the found records and the members' recipes of saved tables into the dataset (changed in place). Returns what
-- was added: { recipes, sources, items, npcs } counts.
---@param dataset table
---@param savedTables table[]
---@return { recipes: integer, sources: integer, items: integer, npcs: integer }
function Tool.Merge(dataset, savedTables)
    local added = { recipes = 0, sources = 0, items = 0, npcs = 0 }
    local function entry(recipeID)
        local recipe = dataset.recipes[recipeID]
        if not recipe then
            recipe = { s = {} }
            dataset.recipes[recipeID] = recipe
            added.recipes = added.recipes + 1
        end
        return recipe
    end
    local function addSource(recipe, source)
        for _, existing in ipairs(recipe.s) do if existing == source then return end end
        recipe.s[#recipe.s + 1] = source
        added.sources = added.sources + 1
    end
    local function noteSkill(recipe, skill)
        if isId(skill) and skill <= 1000 and (not recipe.l or skill < recipe.l) then recipe.l = skill end
    end
    for _, saved in ipairs(savedTables) do
        for _, record in pairs(type(saved.found) == "table" and saved.found or {}) do
            local places = type(record.p) == "table" and record.p or {}
            for key, fact in pairs(type(record.f) == "table" and record.f or {}) do
                local recipeText, kind, refText = tostring(key):match("^(%d+):(%a):?(%d*)$")
                local recipeID, ref = tonumber(recipeText), tonumber(refText)
                if isId(recipeID) and (kind == "g" and not ref or (kind == "t" or kind == "v" or kind == "i") and isId(ref)) then
                    local recipe = entry(recipeID)
                    addSource(recipe, ref and (kind .. ":" .. ref) or kind)
                    if type(fact) == "table" then noteSkill(recipe, fact.l) end
                    if kind == "i" and not dataset.items[ref] then
                        dataset.items[ref] = recipeID
                        added.items = added.items + 1
                    end
                    local place = places[ref]
                    if (kind == "t" or kind == "v") and type(place) == "table" then
                        local npc = dataset.npcs[ref]
                        if not npc then
                            npc = { names = {} }
                            dataset.npcs[ref] = npc
                            added.npcs = added.npcs + 1
                        end
                        if not npc.m and isId(place.m) and isPercent(place.x) and isPercent(place.y) then
                            npc.m, npc.x, npc.y = place.m, place.x, place.y
                        end
                        npc.names = npc.names or {}
                        if type(place.n) == "string" and type(place.loc) == "string" and place.loc:match("^%a%a%u%u$")
                            and not place.n:find("[|%c]") and #place.n <= 64 and not npc.names[place.loc] then
                            npc.names[place.loc] = place.n
                        end
                    end
                end
            end
        end
        -- drops: "<recipe>:<item>:<c|o|f>:<id>" -> source "d:<item>:<c|o|f>:<id>"; a creature's place and name as an npc
        for _, record in pairs(type(saved.found) == "table" and saved.found or {}) do
            for key, drop in pairs(type(record.d) == "table" and record.d or {}) do
                local recipeText, itemText, from, fromText = tostring(key):match("^(%d+):(%d+):(%a):(%d+)$")
                local recipeID, itemID, fromID = tonumber(recipeText), tonumber(itemText), tonumber(fromText)
                local validFrom = (from == "c" or from == "o") and isId(fromID) or (from == "f" and fromID == 0)
                if isId(recipeID) and isId(itemID) and validFrom then
                    addSource(entry(recipeID), "d:" .. itemID .. ":" .. from .. ":" .. fromID)
                    if not dataset.items[itemID] then
                        dataset.items[itemID] = recipeID
                        added.items = added.items + 1
                    end
                    if from == "c" and type(drop) == "table" then
                        local npc = dataset.npcs[fromID]
                        if not npc then
                            npc = { names = {} }
                            dataset.npcs[fromID] = npc
                            added.npcs = added.npcs + 1
                        end
                        if not npc.m and isId(drop.m) and isPercent(drop.x) and isPercent(drop.y) then
                            npc.m, npc.x, npc.y = drop.m, drop.x, drop.y
                        end
                        npc.names = npc.names or {}
                        if type(drop.n) == "string" and type(drop.loc) == "string" and drop.loc:match("^%a%a%u%u$")
                            and not drop.n:find("[|%c]") and #drop.n <= 64 and not npc.names[drop.loc] then
                            npc.names[drop.loc] = drop.n
                        end
                    end
                end
            end
        end
        for _, character in pairs(type(saved.chars) == "table" and saved.chars or {}) do
            for _, profession in pairs(type(character.professions) == "table" and character.professions or {}) do
                for recipeID in pairs(type(profession.recipes) == "table" and profession.recipes or {}) do
                    if isId(recipeID) then
                        local recipe = dataset.recipes[recipeID]
                        if not recipe then addSource(entry(recipeID), "k") end
                    end
                end
            end
        end
    end
    -- a recipe with a real source does not need "k" any more
    for _, recipe in pairs(dataset.recipes) do
        if #recipe.s > 1 then
            for position = #recipe.s, 1, -1 do if recipe.s[position] == "k" then table.remove(recipe.s, position) end end
        end
    end
    return added
end

---@param map table
---@return any[]
local function sortedKeys(map)
    local keys = {}
    for key in pairs(map) do keys[#keys + 1] = key end
    table.sort(keys, function(left, right)
        if type(left) == type(right) then return left < right end
        return type(left) < type(right)
    end)
    return keys
end

---@param text string
---@return string
local function quoted(text) return ("%q"):format(text) end

---@param value number
---@return string
local function number(value)
    if value == math.floor(value) then return ("%d"):format(value) end
    return ("%.1f"):format(value)
end

-- The dataset as the text of Core/Data/RecipeDataset.lua (sorted, so the same data always gives the same file).
---@param dataset table
---@return string
function Tool.Write(dataset)
    local lines = {
        "local addonName, addon = ...",
        "",
        "-- ============================================================================================================== --",
        "-- GENERATED by tools/recipe-dataset.lua from collected saved data. Do not edit by hand: run the tool again.",
        "-- What the game client cannot say about recipes: where one is found on Forever and the skill needed to learn it.",
        "-- Ids and numbers only; names come from the viewer's client (npc names as seen per client language).",
        "--   recipes[recipeID] = { l = skill to learn (nil: unknown), s = { source, ... } }",
        "--                       source: \"t:<npcID>\" trainer, \"i:<itemID>\" recipe item, \"v:<npcID>\" vendor of the recipe item,",
        "--                       \"k\" a member knows it, \"g\" learned elsewhere (quest, other)",
        "--   items[recipeItemID] = recipeID",
        "--   npcs[npcID]         = { m = map id, x = percent, y = percent, names = { [languageCode] = name } }",
        "-- A recipe listed here is proven to exist on Forever.",
        "-- ============================================================================================================== --",
        "",
        "---@class RecipeDatasetEntry",
        "---@field l? integer skill to learn",
        "---@field s string[] sources",
        "",
        "---@class RecipeDatasetNpc",
        "---@field m? integer",
        "---@field x? number",
        "---@field y? number",
        "---@field names? table<string, string>",
        "",
        "---@class RecipeDataset",
        "---@field version integer",
        "---@field recipes table<integer, RecipeDatasetEntry>",
        "---@field items table<integer, integer>",
        "---@field npcs table<integer, RecipeDatasetNpc>",
        "addon.RecipeDataset = {",
        "    version = " .. number(dataset.version) .. ",",
        "    recipes = {",
    }
    for _, recipeID in ipairs(sortedKeys(dataset.recipes)) do
        local recipe = dataset.recipes[recipeID]
        local sources = {}
        local sortedSources = {}
        for index, source in ipairs(recipe.s) do sortedSources[index] = source end
        table.sort(sortedSources)
        for index, source in ipairs(sortedSources) do sources[index] = quoted(source) end
        local skill = recipe.l and ("l = " .. number(recipe.l) .. ", ") or ""
        lines[#lines + 1] = ("        [%d] = { %ss = { %s } },"):format(recipeID, skill, table.concat(sources, ", "))
    end
    lines[#lines + 1] = "    },"
    lines[#lines + 1] = "    items = {"
    for _, itemID in ipairs(sortedKeys(dataset.items)) do
        lines[#lines + 1] = ("        [%d] = %d,"):format(itemID, dataset.items[itemID])
    end
    lines[#lines + 1] = "    },"
    lines[#lines + 1] = "    npcs = {"
    for _, npcID in ipairs(sortedKeys(dataset.npcs)) do
        local npc, fields = dataset.npcs[npcID], {}
        if npc.m then fields[#fields + 1] = ("m = %d, x = %s, y = %s"):format(npc.m, number(npc.x), number(npc.y)) end
        local names = {}
        for _, languageCode in ipairs(sortedKeys(npc.names or {})) do
            names[#names + 1] = ("%s = %s"):format(languageCode, quoted(npc.names[languageCode]))
        end
        fields[#fields + 1] = "names = { " .. table.concat(names, ", ") .. " }"
        lines[#lines + 1] = ("        [%d] = { %s },"):format(npcID, table.concat(fields, ", "))
    end
    lines[#lines + 1] = "    },"
    lines[#lines + 1] = "}"
    return table.concat(lines, "\n") .. "\n"
end

---@param path string
---@return string
local function readFile(path)
    local file = assert(io.open(path, "rb"), "cannot open " .. path)
    local text = file:read("*a")
    file:close()
    return text
end

-- command line: merge every given SavedVariables file into the dataset and write it back
---@param paths string[]
function Tool.Main(paths)
    if #paths == 0 then
        print("usage: luajit tools/recipe-dataset.lua <SavedVariables file> [more files ...]")
        return 1
    end
    local dataset = Tool.ReadDataset(readFile(DATASET_PATH))
    local savedTables = {}
    for _, path in ipairs(paths) do
        for _, saved in ipairs(Tool.ReadSavedVariables(readFile(path))) do savedTables[#savedTables + 1] = saved end
    end
    local added = Tool.Merge(dataset, savedTables)
    if added.recipes + added.sources + added.items + added.npcs == 0 then
        print("nothing new: " .. DATASET_PATH .. " is unchanged")
        return 0
    end
    dataset.version = dataset.version + 1
    local file = assert(io.open(DATASET_PATH, "wb"))
    file:write(Tool.Write(dataset))
    file:close()
    print(("dataset version %d: %d new recipes, %d new sources, %d new recipe items, %d new npcs"):format(dataset.version,
        added.recipes, added.sources, added.items, added.npcs))
    return 0
end

if arg and arg[0] and arg[0]:match("recipe%-dataset%.lua$") then os.exit(Tool.Main({ ... })) end
return Tool
