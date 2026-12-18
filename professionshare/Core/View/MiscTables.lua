local addonName, addon = ...

-- The Misc Items tab: its modes (Recipe items, Keys, Drops, Attunements, Reputation, Professions, Cooldowns, Found recipes, Trainers) and one column table per table mode
-- (ColumnTable); the Cooldowns mode is a grid (UI/CooldownGrid.lua), not a table. Pure.
-- Shown columns, sort and the chosen mode are kept in the SavedVariables `ui` table (local, never sent), one settings
-- key per mode, so each mode remembers its own column choice.
---@class MiscTablesModule
local MiscTables = {}
addon.MiscTables = MiscTables

local Text = addon.Text
local ColumnTable = addon.ColumnTable

---@alias MiscMode "offers"|"keys"|"drops"|"attunements"|"reputation"|"professions"|"cooldowns"|"found"|"trainers"

---@type MiscMode[] dropdown order
MiscTables.MODES = { "offers", "keys", "drops", "attunements", "reputation", "professions", "cooldowns", "found", "trainers" }
MiscTables.DEFAULT_MODE = "offers"

---@param mode MiscMode
---@return string the mode name in the viewer's language
function MiscTables.ModeLabel(mode)
    if mode == "keys" then return Text["Keys"] end
    if mode == "drops" then return Text["Drops"] end
    if mode == "attunements" then return Text["Attunements"] end
    if mode == "reputation" then return Text["Reputation"] end
    if mode == "professions" then return Text["Professions"] end
    if mode == "cooldowns" then return Text["Cooldowns"] end
    if mode == "found" then return Text["Found recipes"] end
    if mode == "trainers" then return Text["Trainers"] end
    return Text["Recipe items"]
end

---@type table<MiscMode, table>
MiscTables.tables = {
    offers = ColumnTable.New({
        columns = {
            { key = "name", width = nil, numeric = false, justify = "LEFT", field = "name", label = function() return Text["Name"] end },
            { key = "profession", width = 110, numeric = false, justify = "LEFT", field = "profession",
                label = function() return Text["Profession"] end },
            { key = "owner", width = 110, numeric = false, justify = "LEFT", field = "ownerName", label = function() return Text["Owner"] end },
            { key = "locations", width = 170, numeric = false, justify = "LEFT", field = "locations",
                label = function() return Text["Where"] end },
            { key = "total", width = 44, numeric = true, justify = "RIGHT", field = "total", label = function() return Text["Count"] end },
            { key = "dibs", width = 70, numeric = true, justify = "RIGHT", field = "dibCount", label = function() return Text["# Dibs"] end },
        },
        columnsSetting = "offerColumns", sortSetting = "offerSort",
        defaultSort = { key = "profession", descending = false }, idField = "key",
    }),
    keys = ColumnTable.New({
        columns = {
            { key = "name", width = nil, numeric = false, justify = "LEFT", field = "name", label = function() return Text["Key"] end },
            { key = "instance", width = 150, numeric = false, justify = "LEFT", field = "instance", label = function() return Text["Opens"] end },
            { key = "holderCount", width = 60, numeric = true, justify = "RIGHT", field = "holderCount",
                label = function() return Text["Holders"] end },
            { key = "holderNames", width = 260, numeric = false, justify = "LEFT", field = "holderNames",
                label = function() return Text["Who has it"] end },
        },
        columnsSetting = "keyColumns", sortSetting = "keySort",
        defaultSort = { key = "instance", descending = false }, idField = "itemID",
    }),
    -- one row per item of rare quality or better that a guild member looted (Core/Data/ItemSources.lua)
    drops = ColumnTable.New({
        columns = {
            { key = "name", width = nil, numeric = false, justify = "LEFT", field = "name", label = function() return Text["Item"] end },
            { key = "place", width = 200, numeric = false, justify = "LEFT", field = "place", label = function() return Text["Drops in"] end },
            { key = "seen", width = 50, numeric = true, justify = "RIGHT", field = "seen", label = function() return Text["Seen"] end },
            { key = "looterCount", width = 60, numeric = true, justify = "RIGHT", field = "looterCount",
                label = function() return Text["Looters"] end },
            { key = "looterNames", width = 200, numeric = false, justify = "LEFT", field = "looterNames",
                label = function() return Text["Who looted it"] end },
            { key = "last", width = 70, numeric = true, justify = "RIGHT", field = "last", label = function() return Text["Last seen"] end,
                hidden = true },
        },
        columnsSetting = "dropColumns", sortSetting = "dropSort",
        defaultSort = { key = "name", descending = false }, idField = "itemID",
    }),
    attunements = ColumnTable.New({
        columns = {
            { key = "name", width = nil, numeric = false, justify = "LEFT", field = "name", label = function() return Text["Raid"] end },
            { key = "attunedCount", width = 60, numeric = true, justify = "RIGHT", field = "attunedCount",
                label = function() return Text["Attuned"] end },
            { key = "attuned", width = 240, numeric = false, justify = "LEFT", field = "attuned", label = function() return Text["Who"] end },
            { key = "missingCount", width = 60, numeric = true, justify = "RIGHT", field = "missingCount",
                label = function() return Text["Missing"] end, hidden = true },
            { key = "missing", width = 200, numeric = false, justify = "LEFT", field = "missing",
                label = function() return Text["Not attuned yet"] end },
        },
        columnsSetting = "attunementColumns", sortSetting = "attunementSort",
        defaultSort = { key = "attunedCount", descending = true }, idField = "key",
    }),
    -- one row per member and faction; Standing sorts by level, then progress inside it
    reputation = ColumnTable.New({
        columns = {
            { key = "name", width = nil, numeric = false, justify = "LEFT", field = "name", label = function() return Text["Faction"] end },
            { key = "player", width = 120, numeric = false, justify = "LEFT", field = "playerName", label = function() return Text["Player"] end },
            { key = "standing", width = 110, numeric = true, justify = "LEFT", field = "standingRank",
                label = function() return Text["Standing"] end },
            { key = "progress", width = 100, numeric = true, justify = "RIGHT", field = "progress",
                label = function() return Text["Progress"] end },
            { key = "updated", width = 90, numeric = true, justify = "RIGHT", field = "updated",
                label = function() return Text["Updated"] end, hidden = true },
        },
        columnsSetting = "reputationColumns", sortSetting = "reputationSort",
        defaultSort = { key = "standing", descending = true }, idField = "key",
    }),
    -- one row per member and profession: who has how much of what
    professions = ColumnTable.New({
        columns = {
            { key = "name", width = nil, numeric = false, justify = "LEFT", field = "playerName", label = function() return Text["Player"] end },
            { key = "profession", width = 130, numeric = false, justify = "LEFT", field = "profession",
                label = function() return Text["Profession"] end },
            { key = "rank", width = 60, numeric = true, justify = "RIGHT", field = "rank", label = function() return Text["Skill"] end },
            { key = "max", width = 50, numeric = true, justify = "RIGHT", field = "max", label = function() return Text["Max"] end },
            { key = "recipes", width = 70, numeric = true, justify = "RIGHT", field = "recipeCount",
                label = function() return Text["Recipes"] end },
            { key = "level", width = 50, numeric = true, justify = "RIGHT", field = "level",
                label = function() return Text["Level"] end, hidden = true },
        },
        columnsSetting = "professionLevelColumns", sortSetting = "professionLevelSort",
        defaultSort = { key = "rank", descending = true }, idField = "key",
    }),
    -- one row per found fact (where a recipe is learned), newest first
    found = ColumnTable.New({
        columns = {
            { key = "name", width = nil, numeric = false, justify = "LEFT", field = "name", label = function() return Text["Recipe"] end },
            { key = "profession", width = 104, numeric = false, justify = "LEFT", field = "profession",
                label = function() return Text["Profession"] end },
            { key = "source", width = 200, numeric = false, justify = "LEFT", field = "source", label = function() return Text["Source"] end },
            { key = "place", width = 150, numeric = false, justify = "LEFT", field = "place", label = function() return Text["Where"] end },
            { key = "finder", width = 100, numeric = false, justify = "LEFT", field = "finder", label = function() return Text["Found by"] end },
            { key = "at", width = 70, numeric = true, justify = "RIGHT", field = "at", label = function() return Text["When"] end },
        },
        columnsSetting = "foundColumns", sortSetting = "foundSort",
        defaultSort = { key = "at", descending = true }, idField = "key",
    }),
    -- one row per trainer npc and profession: who teaches what and where
    trainers = ColumnTable.New({
        columns = {
            { key = "name", width = nil, numeric = false, justify = "LEFT", field = "name", label = function() return Text["Trainer"] end },
            { key = "profession", width = 110, numeric = false, justify = "LEFT", field = "profession",
                label = function() return Text["Profession"] end },
            { key = "place", width = 170, numeric = false, justify = "LEFT", field = "place", label = function() return Text["Where"] end },
            { key = "recipes", width = 60, numeric = true, justify = "RIGHT", field = "recipeCount",
                label = function() return Text["Recipes"] end },
            { key = "skill", width = 70, numeric = true, justify = "RIGHT", field = "skillMin", label = function() return Text["Skill"] end },
            { key = "finder", width = 100, numeric = false, justify = "LEFT", field = "finder", label = function() return Text["Found by"] end },
            { key = "at", width = 70, numeric = true, justify = "RIGHT", field = "at", label = function() return Text["When"] end,
                hidden = true },
        },
        columnsSetting = "trainerColumns", sortSetting = "trainerSort",
        defaultSort = { key = "profession", descending = false }, idField = "key",
    }),
}

-- whether the mode shows a grid instead of a table
---@param mode any
---@return boolean
function MiscTables.IsGrid(mode) return mode == "cooldowns" end

---@param interfaceSettings table|nil
---@return MiscMode
function MiscTables.GetMode(interfaceSettings)
    local storedMode = type(interfaceSettings) == "table" and interfaceSettings.miscMode or nil
    if MiscTables.tables[storedMode] or MiscTables.IsGrid(storedMode) then return storedMode end
    return MiscTables.DEFAULT_MODE
end

---@param interfaceSettings table|nil
---@param mode any
function MiscTables.SetMode(interfaceSettings, mode)
    if type(interfaceSettings) ~= "table" or not (MiscTables.tables[mode] or MiscTables.IsGrid(mode)) then return end
    interfaceSettings.miscMode = mode
end

---@param mode MiscMode
---@return table the column table of that mode (grid modes: the default mode's, never shown)
function MiscTables.Table(mode) return MiscTables.tables[mode] or MiscTables.tables[MiscTables.DEFAULT_MODE] end
