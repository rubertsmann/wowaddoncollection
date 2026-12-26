local addonName, addon = ...

-- Opt-in sharing. Nothing of mine goes to the guild until the player has chosen "share" (the question on the first
-- opening of the window, or the Privacy switch in the settings). Until then, and after "only read", the client still
-- pulls and shows what guild members share, but it announces none of its own records (HELLO revision 0 or none, WANT
-- for my name unanswered), answers no catalog request, sends no recipe drop or drop answer, and takes no part in orders
-- or dibs. Records a member already received stay on that member's client: switching off stops new sends, it does not
-- take anything back.
-- While sharing, single kinds of data can be held back (reputation, keys and attunements, craft cooldowns, found places,
-- developer diagnostics, where I looted rare items). Counts of quest line items are the one kind that stays held back
-- until the player turns its switch on. Messages the player writes to the developer are always sent: the player asks for that.
-- Two of the kinds (quest line items, looted rare items) also need the tracking switch: off until the player turns it on.
-- While it is off nothing of them is read from the game, stored, sent or asked for; records already stored are kept.
-- Stored in db.ui.privacy and db.ui.tracking (this account, local only). Pure: no WoW calls.

---@class PrivacyModule
local Privacy = {}
addon.Privacy = Privacy

---@type table<string, boolean> the switches that work while sharing is on, with their default
Privacy.DEFAULTS = { rep = true, access = true, cds = true, found = true, diagnostics = true, qitems = false,
    lootp = true }

-- the switch that decides a record kind of Sync (nil: the main switch alone)
---@type table<string, string>
Privacy.KIND_SWITCH = { rep = "rep", access = "access", cds = "cds", found = "found", diagnostics = "diagnostics",
    qitems = "qitems", lootp = "lootp" }

-- the record kinds that exist only while tracking is on
---@type table<string, boolean>
Privacy.TRACKED_KINDS = { qitems = true, lootp = true }

---@param settings table|nil db.ui
---@return table|nil
local function stored(settings)
    if type(settings) == "table" and type(settings.privacy) == "table" then return settings.privacy end
    return nil
end

-- Whether the player has answered the sharing question.
---@param settings table|nil
---@return boolean
function Privacy.Asked(settings)
    local privacy = stored(settings)
    return privacy ~= nil and type(privacy.share) == "boolean"
end

-- Whether my data is shared: only after the player chose so.
---@param settings table|nil
---@return boolean
function Privacy.Sharing(settings)
    local privacy = stored(settings)
    return privacy ~= nil and privacy.share == true
end

---@param settings table|nil
---@param settingKey string "share" or a key of DEFAULTS
---@return boolean
function Privacy.Get(settings, settingKey)
    if settingKey == "share" then return Privacy.Sharing(settings) end
    local privacy, defaultValue = stored(settings), Privacy.DEFAULTS[settingKey]
    local value = privacy and privacy[settingKey]
    if type(value) ~= "boolean" then return defaultValue == true end
    return value
end

---@param settings table|nil
---@param settingKey string
---@param value boolean
---@return boolean changed
function Privacy.Set(settings, settingKey, value)
    if type(settings) ~= "table" or type(value) ~= "boolean" then return false end
    if settingKey ~= "share" and Privacy.DEFAULTS[settingKey] == nil then return false end
    settings.privacy = stored(settings) or {}
    settings.privacy[settingKey] = value
    return true
end

-- Whether loot places, quest line item counts and quest screens are tracked at all (off by default).
---@param settings table|nil
---@return boolean
function Privacy.Tracking(settings) return type(settings) == "table" and settings.tracking == true end

---@param settings table|nil
---@param value boolean
---@return boolean changed
function Privacy.SetTracking(settings, value)
    if type(settings) ~= "table" or type(value) ~= "boolean" then return false end
    settings.tracking = value or nil
    return true
end

-- Whether records of this kind are kept up to date on this client (mine and those of the guild).
---@param settings table|nil
---@param kindName string
---@return boolean
function Privacy.Tracks(settings, kindName)
    return not Privacy.TRACKED_KINDS[kindName] or Privacy.Tracking(settings)
end

-- Whether a kind of my data may go out: "char", "offers", "rep", "access", "cds", "qitems", "lootp", "found",
-- "feedback", "diagnostics".
---@param settings table|nil
---@param kindName string
---@return boolean
function Privacy.Shares(settings, kindName)
    if kindName == "feedback" then return true end
    if not Privacy.Sharing(settings) or not Privacy.Tracks(settings, kindName) then return false end
    local switch = Privacy.KIND_SWITCH[kindName]
    if not switch then return true end
    return Privacy.Get(settings, switch)
end
