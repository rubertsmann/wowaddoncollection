-- The state of the player's buffs and target debuffs when the client may hide them: live reads while readable, then
-- the last read before they were hidden, then the player's own casts. PURE Lua: no WoW calls; times are parameters.
local _, addon = ...

local Tracker = {}
addon.Tracker = Tracker

---@return table tracker
function Tracker.New()
    return { live = {}, casts = {}, targetChangedAt = -math.huge }
end

---@param kind string "buff" or "debuff"
---@param name string spell name (ranks share it)
---@return string key
function Tracker.Key(kind, name) return kind .. ":" .. name end

-- A live read of one aura. `aura` nil means the client showed that it is not there.
---@param tracker table
---@param key string
---@param aura table|nil { expires: number (0 = no end), duration: number }
---@param now number
function Tracker.Live(tracker, key, aura, now)
    if aura then
        tracker.live[key] = { at = now, expires = aura.expires, duration = aura.duration }
    else
        tracker.live[key] = { at = now, missing = true }
    end
end

---@param tracker table
---@param name string
---@param now number
function Tracker.Cast(tracker, name, now) tracker.casts[name] = now end

-- The kind of a buff the player put on another unit, told apart by the unit's name (names stay in memory only).
---@param unitName string
---@return string kind
function Tracker.OnKind(unitName) return "on:" .. unitName end

-- A cast of the player on a named unit (the cast event names the unit even in combat).
---@param tracker table
---@param name string spell name
---@param unitName string
---@param now number
function Tracker.CastOn(tracker, name, unitName, now)
    tracker.casts[Tracker.Key(Tracker.OnKind(unitName), name)] = now
end

-- The fight's start (nil outside a fight): a buff read before it counts from here.
---@param tracker table
---@param now number|nil
function Tracker.CombatStarted(tracker, now) tracker.combatStart = now end

---@param tracker table
---@param now number
function Tracker.TargetChanged(tracker, now)
    tracker.targetChangedAt = now
    for key in pairs(tracker.live) do
        if key:find("^debuff:") then tracker.live[key] = nil end
    end
end

---@param expires number
---@param now number
---@return boolean up
---@return number remaining (math.huge without an end)
local function fromExpiry(expires, now)
    if expires == 0 then return true, math.huge end
    local remaining = expires - now
    return remaining > 0, math.max(0, remaining)
end

-- The state of one aura now.
---@param tracker table
---@param kind string "buff" or "debuff"
---@param name string
---@param now number
---@param readable boolean whether the client lets the addon read auras right now
---@param duration number|nil the aura's duration (learned or the condition's fallback) for a cast without a read
---@return table state { up: boolean|nil, remaining: number|nil, source: string }
function Tracker.State(tracker, kind, name, now, readable, duration)
    local key = Tracker.Key(kind, name)
    local live = tracker.live[key]
    if readable and live and live.at >= now then
        if live.missing then return { up = false, remaining = 0, source = "live" } end
        local up, remaining = fromExpiry(live.expires, now)
        return { up = up, remaining = remaining, source = "live" }
    end
    local onUnit = kind:sub(1, 3) == "on:"
    local castAt = tracker.casts[onUnit and key or name]
    local since = kind == "debuff" and tracker.targetChangedAt or -math.huge
    local liveIsNewer = live and (not castAt or live.at >= castAt)
    if castAt and castAt > since and not liveIsNewer then
        if not duration then return { up = true, remaining = nil, source = "timer", since = castAt } end
        local up, remaining = fromExpiry(castAt + duration, now)
        return { up = up, remaining = remaining, source = "timer", since = castAt }
    end
    if live then
        if live.missing then return { up = false, remaining = 0, source = "pre-combat" } end
        local up, remaining = fromExpiry(live.expires, now)
        return { up = up, remaining = remaining, source = "pre-combat", since = tracker.combatStart or live.at }
    end
    if kind == "debuff" and since > -math.huge then return { up = false, remaining = 0, source = "timer" } end
    -- every cast of the player is followed, so a buff never cast on this unit and never read on it is not there
    if onUnit then return { up = false, remaining = 0, source = "timer" } end
    return { up = nil, remaining = nil, source = readable and "unknown" or "hidden" }
end
