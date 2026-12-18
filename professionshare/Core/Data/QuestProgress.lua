local addonName, addon = ...

-- Quest progress set by hand in the Quests tab, for when the game's answer is wrong or missing (a quest done before the
-- client could tell, a flag the server never sets). Per character, recorded on this client only and never sent.
-- An override remembers whether the game called the quest done when it was set; as soon as the game's answer changes,
-- the override is dropped and the game decides again, so a wrong tick never hides real progress for long.
--   qdone[characterName][questID] = { d = done by hand (true/false), g = the game called it done then, t = when set }
---@class QuestProgressModule
local QuestProgress = {}
addon.QuestProgress = QuestProgress

QuestProgress.MAXIMUM_PER_CHARACTER = 1000
QuestProgress.MAXIMUM_CHARACTERS = 100
local MAXIMUM_ID = 2147483647
local MAXIMUM_NAME_BYTES = 64

local Utility = addon.Utility

---@param value any
---@return integer|nil
local function id(value) return Utility.SafeInteger(value, 1, MAXIMUM_ID) end

---@return table<string, table<integer, table>>
local function progressTable()
    local database = addon.Store.db
    if type(database.qdone) ~= "table" then database.qdone = {} end
    return database.qdone
end

---@param character string|nil
---@param create boolean
---@return table<integer, table>|nil
local function characterTable(character, create)
    if type(character) ~= "string" or character == "" then return nil end
    local all = progressTable()
    if type(all[character]) ~= "table" then
        if not create then return nil end
        all[character] = {}
    end
    return all[character]
end

-- drops the oldest overrides until at most MAXIMUM_PER_CHARACTER are left
---@param overrides table<integer, table>
local function prune(overrides)
    local questIDs = {}
    for questID in pairs(overrides) do questIDs[#questIDs + 1] = questID end
    if #questIDs <= QuestProgress.MAXIMUM_PER_CHARACTER then return end
    table.sort(questIDs, function(left, right)
        local leftTime, rightTime = overrides[left].t or 0, overrides[right].t or 0
        if leftTime ~= rightTime then return leftTime < rightTime end
        return left < right
    end)
    for index = 1, #questIDs - QuestProgress.MAXIMUM_PER_CHARACTER do overrides[questIDs[index]] = nil end
end

---@class QuestProgressState
---@field state "done"|"log"|"open"|nil the state to show: the override's, else the game's
---@field manual boolean the state was set by hand
---@field game "done"|"log"|"open"|nil what the game says

-- The state to show for a quest of `character`: an override wins while the game still says what it said when the
-- override was set; once the game's answer changed, the override is dropped (an unknown game state keeps it).
---@param questID integer
---@param gameState "done"|"log"|"open"|nil
---@param character string|nil
---@return QuestProgressState
function QuestProgress.Effective(questID, gameState, character)
    local result = { state = gameState, manual = false, game = gameState }
    local overrides = characterTable(character, false)
    local entry = overrides and overrides[questID]
    if type(entry) ~= "table" then return result end
    if gameState ~= nil and (gameState == "done") ~= entry.g then
        overrides[questID] = nil
        return result
    end
    result.manual = true
    if entry.d then
        result.state = "done"
    elseif gameState == "done" or gameState == nil then
        result.state = "open"
    end
    return result
end

-- Sets a quest done or not done by hand. When the game already says the same, the override is removed instead.
-- Returns whether an override is stored now.
---@param questID integer
---@param done boolean
---@param gameState "done"|"log"|"open"|nil
---@param character string|nil
---@param now integer
---@return boolean
function QuestProgress.Set(questID, done, gameState, character, now)
    if not id(questID) then return false end
    local gameDone = gameState == "done"
    local overrides = characterTable(character, done ~= gameDone)
    if not overrides then return false end
    if (done and true or false) == gameDone then
        overrides[questID] = nil
        return false
    end
    overrides[questID] = { d = done and true or false, g = gameDone, t = Utility.SafeInteger(now, 0, MAXIMUM_ID) or 0 }
    prune(overrides)
    return true
end

-- Repairs a loaded qdone table in place: bad characters, quests and fields are dropped. Returns how many were dropped.
---@param savedVariables table
---@return integer
function QuestProgress.SanitizePersisted(savedVariables)
    if type(savedVariables.qdone) ~= "table" then savedVariables.qdone = {} return 0 end
    local clean, dropped, characters = {}, 0, 0
    for character, overrides in pairs(savedVariables.qdone) do
        local name = Utility.CleanString(character, MAXIMUM_NAME_BYTES)
        if type(character) == "string" and name == character and name ~= "" and type(overrides) == "table"
            and characters < QuestProgress.MAXIMUM_CHARACTERS then
            characters = characters + 1
            local cleanOverrides = {}
            for questID, entry in pairs(overrides) do
                if id(questID) and type(entry) == "table" and type(entry.d) == "boolean" and type(entry.g) == "boolean"
                    and entry.d ~= entry.g then
                    cleanOverrides[questID] = { d = entry.d, g = entry.g, t = Utility.SafeInteger(entry.t, 0, MAXIMUM_ID) or 0 }
                else
                    dropped = dropped + 1
                end
            end
            local before = Utility.Count(cleanOverrides)
            prune(cleanOverrides)
            dropped = dropped + before - Utility.Count(cleanOverrides)
            if next(cleanOverrides) then clean[character] = cleanOverrides end
        else
            dropped = dropped + 1
        end
    end
    savedVariables.qdone = clean
    return dropped
end
