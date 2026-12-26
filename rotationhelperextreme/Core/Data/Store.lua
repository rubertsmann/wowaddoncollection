-- Saved settings: profiles of rules, the active profile per character, the window, learned aura durations.
-- PURE Lua: no WoW calls. The caller passes the SavedVariables table, the character key and the class.
local _, addon = ...

local Store = {}
addon.Store = Store

Store.SCHEMA = 2
Store.DEFAULT_PROFILE = "Default"
Store.SHAMAN_PROFILE = "Shaman leveling"
Store.MAX_NAME_LENGTH = 32
Store.DEFAULT_NEXT_COUNT = 3   -- small "up next" icons beside the big one
Store.MAX_NEXT_COUNT = 8
Store.KINDS = { "ready", "usable", "buff", "debuff", "totem", "combat", "target", "casting", "groupdebuff", "targetbuff",
    "targetmybuff", "focusmybuff" }
Store.DISPEL_TYPES = { "Poison", "Disease", "Magic", "Curse" }
-- the dispel type a new condition of these kinds starts with
local DEFAULT_DISPEL = { groupdebuff = "Poison", targetbuff = "Magic" }
Store.TOTEM_SLOTS = { "fire", "earth", "water", "air" }   -- GetTotemTimeLeft slot order

local KNOWN_KIND = {}
for _, kind in ipairs(Store.KINDS) do KNOWN_KIND[kind] = true end

-- Spell ids of the shaman preset (the player's ranks; rules match other ranks of the same spell by name).
local SHAMAN = { WINDFURY_TOTEM = 10613, LIGHTNING_SHIELD = 10431, FARSEER = 425336, STORMSTRIKE = 17364, EARTH_SHOCK = 10412 }

local db

---@param kind string
---@param fields table|nil
---@return table condition
function Store.NewCondition(kind, fields)
    local condition = { kind = KNOWN_KIND[kind] and kind or "ready", enabled = true, negate = false, seconds = 0 }
    condition.dispel = DEFAULT_DISPEL[condition.kind]
    for key, value in pairs(fields or {}) do condition[key] = value end
    return condition
end

---@param spellId number
---@param conditions table[]|nil
---@return table rule
function Store.NewRule(spellId, conditions)
    return { spell = spellId, enabled = true, checkReady = true, match = "all", conditions = conditions or {} }
end

---@return table profile
function Store.ShamanPreset()
    return { rules = {
        Store.NewRule(SHAMAN.WINDFURY_TOTEM, { Store.NewCondition("totem", { slot = 4, seconds = 3, negate = true }) }),
        Store.NewRule(SHAMAN.LIGHTNING_SHIELD, { Store.NewCondition("buff", { seconds = 0, negate = true }) }),
        Store.NewRule(SHAMAN.FARSEER, { Store.NewCondition("buff", { seconds = 0, negate = true }) }),
        Store.NewRule(SHAMAN.STORMSTRIKE, { Store.NewCondition("target") }),
        Store.NewRule(SHAMAN.EARTH_SHOCK, { Store.NewCondition("target"),
            Store.NewCondition("ready", { spell = SHAMAN.STORMSTRIKE, negate = true }) }),
    } }
end

local function ensureTables(saved)
    saved.profiles = type(saved.profiles) == "table" and saved.profiles or {}
    saved.characters = type(saved.characters) == "table" and saved.characters or {}
    saved.display = type(saved.display) == "table" and saved.display or {}
    saved.minimap = type(saved.minimap) == "table" and saved.minimap or {}
    saved.fights = type(saved.fights) == "table" and saved.fights or {}
    saved.learned = type(saved.learned) == "table" and saved.learned or {}
    saved.learned.durations = type(saved.learned.durations) == "table" and saved.learned.durations or {}
    saved.probe = type(saved.probe) == "table" and saved.probe or {}
end

-- Loads (and migrates) the SavedVariables table; returns it, so the caller stores it back in the global.
---@param saved table|nil
---@param characterKey string
---@param classTag string|nil e.g. "SHAMAN"
---@return table saved
function Store.Init(saved, characterKey, classTag)
    db = type(saved) == "table" and saved or {}
    ensureTables(db)
    db.schema = Store.SCHEMA
    if next(db.profiles) == nil then db.profiles[Store.DEFAULT_PROFILE] = { rules = {} } end
    if classTag == "SHAMAN" and not db.profiles[Store.SHAMAN_PROFILE] and not db.shamanPresetMade then
        db.profiles[Store.SHAMAN_PROFILE] = Store.ShamanPreset()
        db.shamanPresetMade = true
    end
    local character = db.characters[characterKey]
    if type(character) ~= "table" then
        character = { profile = (classTag == "SHAMAN" and db.profiles[Store.SHAMAN_PROFILE]) and Store.SHAMAN_PROFILE
            or Store.DEFAULT_PROFILE }
        db.characters[characterKey] = character
    end
    Store.characterKey = characterKey
    if not db.profiles[character.profile] then character.profile = Store.FirstProfileName() end
    return db
end

---@return table
function Store.Saved() return db end

---@return string[] names sorted
function Store.ProfileNames()
    local names = {}
    for name in pairs(db.profiles) do names[#names + 1] = name end
    table.sort(names)
    return names
end

---@return string
function Store.FirstProfileName()
    local names = Store.ProfileNames()
    if #names == 0 then
        db.profiles[Store.DEFAULT_PROFILE] = { rules = {} }
        return Store.DEFAULT_PROFILE
    end
    return names[1]
end

---@return string name
---@return table profile
function Store.Active()
    local character = db.characters[Store.characterKey]
    if not db.profiles[character.profile] then character.profile = Store.FirstProfileName() end
    return character.profile, db.profiles[character.profile]
end

---@param name string
---@return boolean switched
function Store.SetActive(name)
    if not db.profiles[name] then return false end
    db.characters[Store.characterKey].profile = name
    return true
end

-- A profile name the user typed: trimmed, at most MAX_NAME_LENGTH bytes, not empty.
---@param name any
---@return string|nil
function Store.CleanName(name)
    if type(name) ~= "string" then return nil end
    name = name:gsub("^%s+", ""):gsub("%s+$", ""):sub(1, Store.MAX_NAME_LENGTH)
    if name == "" then return nil end
    return name
end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, inner in pairs(value) do result[key] = copy(inner) end
    return result
end

---@param name string
---@param from string|nil profile to copy, nil for an empty one
---@return boolean created
---@return string|nil problem
function Store.CreateProfile(name, from)
    name = Store.CleanName(name)
    if not name then return false, "empty name" end
    if db.profiles[name] then return false, "a profile with that name exists" end
    db.profiles[name] = from and db.profiles[from] and copy(db.profiles[from]) or { rules = {} }
    return true
end

-- A new profile holding a copy of `profile` (a template's rules).
---@param name string
---@param profile table { rules }
---@return boolean created
---@return string|nil problem
function Store.CreateProfileFrom(name, profile)
    local created, problem = Store.CreateProfile(name)
    if not created then return false, problem end
    db.profiles[Store.CleanName(name)] = copy(profile)
    return true
end

---@param oldName string
---@param newName string
---@return boolean renamed
---@return string|nil problem
function Store.RenameProfile(oldName, newName)
    newName = Store.CleanName(newName)
    if not newName then return false, "empty name" end
    if not db.profiles[oldName] then return false, "no such profile" end
    if db.profiles[newName] then return false, "a profile with that name exists" end
    db.profiles[newName], db.profiles[oldName] = db.profiles[oldName], nil
    for _, character in pairs(db.characters) do
        if character.profile == oldName then character.profile = newName end
    end
    return true
end

-- Deletes a profile; characters using it move to the first remaining one (a new empty one when none is left).
---@param name string
---@return boolean deleted
function Store.DeleteProfile(name)
    if not db.profiles[name] then return false end
    db.profiles[name] = nil
    local fallback = Store.FirstProfileName()
    for _, character in pairs(db.characters) do
        if character.profile == name then character.profile = fallback end
    end
    return true
end

---@param profile table
---@param spellId number
---@return integer index of the new rule
function Store.AddRule(profile, spellId)
    profile.rules[#profile.rules + 1] = Store.NewRule(spellId)
    return #profile.rules
end

---@param profile table
---@param index integer
---@param direction integer -1 up, 1 down
---@return integer index after the move
function Store.MoveRule(profile, index, direction)
    local target = index + direction
    if not profile.rules[index] or target < 1 or target > #profile.rules then return index end
    profile.rules[index], profile.rules[target] = profile.rules[target], profile.rules[index]
    return target
end

---@param profile table
---@param index integer
function Store.RemoveRule(profile, index)
    if profile.rules[index] then table.remove(profile.rules, index) end
end

---@param rule table
---@param kind string
---@return integer index of the new condition
function Store.AddCondition(rule, kind)
    rule.conditions = rule.conditions or {}
    local condition = Store.NewCondition(kind)
    if condition.kind == "totem" then condition.slot = 4 end
    rule.conditions[#rule.conditions + 1] = condition
    return #rule.conditions
end

---@param condition table
---@param kind string
function Store.SetConditionKind(condition, kind)
    if not KNOWN_KIND[kind] then return end
    condition.kind = kind
    if kind == "totem" and not condition.slot then condition.slot = 4 end
    if DEFAULT_DISPEL[kind] and not condition.dispel then condition.dispel = DEFAULT_DISPEL[kind] end
end

---@param rule table
---@param index integer
function Store.RemoveCondition(rule, index)
    if rule.conditions and rule.conditions[index] then table.remove(rule.conditions, index) end
end

---@param key string "buff:<name>" or "debuff:<name>"
---@param seconds number
function Store.LearnDuration(key, seconds)
    if type(seconds) == "number" and seconds > 0 then db.learned.durations[key] = seconds end
end

---@return table<string, number>
function Store.Durations() return db.learned.durations end

---@return integer count of "up next" icons the window shows
function Store.NextCount()
    local count = tonumber(db.display.nextCount)
    if not count then return Store.DEFAULT_NEXT_COUNT end
    return math.max(0, math.min(Store.MAX_NEXT_COUNT, math.floor(count)))
end

---@param count number
---@return integer stored count (clamped to 0..MAX_NEXT_COUNT)
function Store.SetNextCount(count)
    db.display.nextCount = math.max(0, math.min(Store.MAX_NEXT_COUNT, math.floor(tonumber(count) or Store.DEFAULT_NEXT_COUNT)))
    return db.display.nextCount
end
