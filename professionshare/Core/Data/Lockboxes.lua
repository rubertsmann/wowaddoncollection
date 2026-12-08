local addonName, addon = ...

-- Lockboxes a rogue opens with Pick Lock, by item id, with the Lockpicking skill each needs. The ids and skills are
-- the classic values; a skill read from the item's own tooltip in the client (Api.BagLockboxes) wins over this list.
-- Pure: no WoW calls.

---@class LockboxesModule
local Lockboxes = {}
addon.Lockboxes = Lockboxes

-- itemID -> Lockpicking skill needed
---@type table<integer, integer>
Lockboxes.REQUIRED_SKILL = {
    [4632] = 1,     -- Ornate Bronze Lockbox
    [4633] = 25,    -- Heavy Bronze Lockbox
    [4634] = 70,    -- Iron Lockbox
    [4636] = 125,   -- Strong Iron Lockbox
    [4637] = 175,   -- Steel Lockbox
    [4638] = 225,   -- Reinforced Steel Lockbox
    [5758] = 225,   -- Mithril Lockbox
    [5759] = 225,   -- Thorium Lockbox
    [5760] = 225,   -- Eternium Lockbox
    [6354] = 1,     -- Small Locked Chest
    [6355] = 70,    -- Sturdy Locked Chest
    [13875] = 175,  -- Ironbound Locked Chest
    [13918] = 250,  -- Reinforced Locked Chest
    [16882] = 1,    -- Battered Junkbox
    [16883] = 70,   -- Worn Junkbox
    [16884] = 175,  -- Sturdy Junkbox
    [16885] = 250,  -- Heavy Junkbox
}

Lockboxes.MAXIMUM_SKILL = 400
-- the most boxes one lockbox mail (and one job) carries
Lockboxes.MAXIMUM_BOXES = 12

-- skills read from tooltips in this session (itemID -> skill); set by the client, never stored or sent
---@type table<integer, integer>
Lockboxes.learned = {}

---@param itemID any
---@return boolean
function Lockboxes.IsLockbox(itemID)
    return type(itemID) == "number" and (Lockboxes.REQUIRED_SKILL[itemID] ~= nil or Lockboxes.learned[itemID] ~= nil)
end

-- The skill one box needs (tooltip value first), or nil when it is not a known lockbox.
---@param itemID any
---@return integer|nil
function Lockboxes.Skill(itemID)
    if type(itemID) ~= "number" then return nil end
    return Lockboxes.learned[itemID] or Lockboxes.REQUIRED_SKILL[itemID]
end

-- Remembers the skill the client read from a box's tooltip.
---@param itemID any
---@param skill any
---@return boolean stored
function Lockboxes.Learn(itemID, skill)
    local Utility = addon.Utility
    if not Utility.SafeInteger(itemID, 1, 2147483647) or not Utility.SafeInteger(skill, 1, Lockboxes.MAXIMUM_SKILL) then
        return false
    end
    Lockboxes.learned[itemID] = skill
    return true
end

-- The highest skill any of `itemIDs` needs; nil when the list is empty or holds an item that is no lockbox.
---@param itemIDs integer[]
---@return integer|nil
function Lockboxes.RequiredSkill(itemIDs)
    if type(itemIDs) ~= "table" or #itemIDs == 0 then return nil end
    local highest = 0
    for _, itemID in ipairs(itemIDs) do
        local skill = Lockboxes.Skill(itemID)
        if not skill then return nil end
        if skill > highest then highest = skill end
    end
    return highest
end

-- Whether a rogue with `skill` (nil: unknown) opens every box of `itemIDs`: true, false, or nil when unknown.
---@param skill integer|nil
---@param itemIDs integer[]
---@return boolean|nil
function Lockboxes.CanOpen(skill, itemIDs)
    local needed = Lockboxes.RequiredSkill(itemIDs)
    if not needed then return false end
    if type(skill) ~= "number" then return nil end
    return skill >= needed
end

---@class LockboxRogue
---@field name string
---@field skill? integer
---@field online boolean
---@field lastSeen? integer server time, 0 or nil when unknown
---@field canOpen boolean|nil true, false (too low) or nil (skill unknown)
---@field needed integer the skill the boxes need

-- The rogue dropdown: every candidate (name, skill?, online, lastSeen?) with whether they can open `itemIDs`.
-- Rogues who can come first, then those of unknown skill, then those too low; within each, online first, then the
-- most recently seen, then by name.
---@param candidates { name: string, skill?: integer, online: boolean, lastSeen?: integer }[]
---@param itemIDs integer[]
---@param myName? string left out of the list
---@return LockboxRogue[]
function Lockboxes.RankRogues(candidates, itemIDs, myName)
    local needed = Lockboxes.RequiredSkill(itemIDs) or 0
    local ranked = {}
    for _, candidate in ipairs(candidates or {}) do
        if type(candidate) == "table" and type(candidate.name) == "string" and candidate.name ~= myName then
            ranked[#ranked + 1] = { name = candidate.name, skill = candidate.skill, online = candidate.online == true,
                lastSeen = candidate.lastSeen, canOpen = Lockboxes.CanOpen(candidate.skill, itemIDs), needed = needed }
        end
    end
    local function group(rogue)
        if rogue.canOpen == true then return 1 end
        if rogue.canOpen == nil then return 2 end
        return 3
    end
    table.sort(ranked, function(left, right)
        local leftGroup, rightGroup = group(left), group(right)
        if leftGroup ~= rightGroup then return leftGroup < rightGroup end
        if left.online ~= right.online then return left.online end
        local leftSeen, rightSeen = left.lastSeen or 0, right.lastSeen or 0
        if leftSeen ~= rightSeen then return leftSeen > rightSeen end
        return left.name < right.name
    end)
    return ranked
end
